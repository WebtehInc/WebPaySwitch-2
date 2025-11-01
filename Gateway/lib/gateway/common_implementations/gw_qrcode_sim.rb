module Gateway::CommonImplementations
  class GwQrCodeSim < Gateway::BaseGateway
    Gateway::Registry.gateways.add('QrCodeSim' => self)

    include Gateway::Helpers
    include Gateway::DirectPaymentsHelper

    alias_method :fl, :force_length


    def prepare
      # TODO: until I find a good solution for this -_-
      @dont_need_original_transaction_elements = true
      super

      if not ['direct_payment', 'technical_reversal', 'auto_reversal', 'refund'].include?(transaction_type)
        validation_error!(ResponseCode::RC_UNSUPPORTED_TRANSACTION_TYPE, prepend: 'QrCodeSim', append: transaction_type)
      end

      if transaction_type == 'direct_payment'
        qr_code_type = ctx.request[:qr_code_type]
        if not ['none'].include?(qr_code_type)
          validation_error!(ResponseCode::RC_VALIDATION_ERROR, prepend: 'QrCodeSim', append: "unsupported qr_code_type #{qr_code_type}")
        end
      end

      ctx
    end

    def commit
      acq_response.set(acq_request)

      if transaction_type == 'direct_payment'
        acq_response.set direct_payment(ctx)
      elsif ['technical_reversal', 'auto_reversal', 'refund'].include? transaction_type
        acq_response.set refund(ctx)
      else
        raise "unhandled scenario in #{self.class}#commit : #{transaction_type}"
      end

      ctx
    end

    def rollback
      return ctx if transaction_type == 'prepare'

      if transaction_type =~ /_reversal/
        initiate_saf_autoreversal(ctx.template_transaction) if ctx.template_transaction
      else
        initiate_saf_autoreversal(ctx.trx)
      end

      ctx
    end

    def should_have_tacq?
      false
    end

    def process_callback request, options = {}
      # Handling of DirectPaymentApi::CallbackTest#test_post_callback_with_raw_input
      if request.is_a?(StringIO)
        request = JSON.parse(request.read).with_indifferent_access
      end

      # STEP 1: parsing of the raw request happens here - the parsed version goes into ctx[:request]
      ctx[:request] = request
      acq_trx_id = request[:uuid] # we fake parsing of the request and finding the acquirers' trx id

      # STEP 2: once we know the acquirers' transaction id with which we can find our transaction_id, we fetch it
      # and expand the Context
      update_ctx_with_transaction_from_acquirer! acq_trx_id, options

      # STEP 3: perform authentication of the callback here
      hack_validation_error('Not Authorized') if ctx[:request][:status] == 'authentication-error'
      enable_rollback!

      # STEP 4: process the request - set ctx[:response] & ctx[:acq_response]
      if ctx[:request][:status] == 'test-error'
        raise "testing error!"
      end
      ctx[:response] = ctx.request.to_json

      response_code = "ResponseCode::RC_#{ctx.request[:status].upcase}".constantize rescue ResponseCode::RC_APPROVED
      ctx[:acq_response] = {
        response_code: response_code,
        acq_response_code: response_code.status,
        acq_response_message: "ACQ: #{response_code.response_message}",
      }

      ctx
    end


    private

    def direct_payment ctx
      areq = ctx.acq_request
      mock_acq_reference_number = areq.reference_number*2
      mock_iban = generate_iban

      mock_payment_string = [
        areq.trx_uuid, areq.amount, areq.currency, mock_iban, mock_acq_reference_number
      ].
        join(',')

      mock_rc = map_response_code

      ctx[:api_call_sent] = true  # Necessary to provoke a rollback in case of exception
      # MOCK API CALL HAPPENS HERE ! AFTER :api_call_sent IS SET TRUE
      # That said - in implementations such as KeksPay there's no api call here at all, just building of the mock payment
      # string
      resp = {
        qr_text: mock_payment_string,
        reference: mock_acq_reference_number,
        response_code: mock_rc.status,
        response_message: "ACQ: #{mock_rc.response_message}",
      }

      rv = Gateway::Helpers::AcqResponse.new
      rv.approval_code = resp[:reference]
      rv.response_code = mock_rc
      rv.acq_response_code = resp[:response_code]
      rv.acq_response_message = resp[:response_message]
      rv.qr_text = mock_payment_string
      rv.input_timeout = 90
      rv.fadeout_timeout = 30

      # not really necessary, but to illustrate how other stuff can be returned here
      rv.custom_attributes = {
        iban: mock_iban
      }

      # store the trx reference for the acquirer so we can load it from the callback
      DirectPayment::TrxCache.store(ctx.trx, uuid: "#{acquirer_logid}/#{ctx.trx.trx_uuid}")

      rv
    end

    def refund ctx
      mock_rc = map_response_code default: ResponseCode::RC_APPROVED

      ctx[:api_call_sent] = true  # Necessary to provoke a rollback in case of exception
      # MOCK API CALL HAPPENS HERE ! AFTER :api_call_sent IS SET TRUE
      resp = {
        reference: TestableSecureRandom.rand(10**8),
        response_code: mock_rc.status,
        response_message: "ACQ: #{mock_rc.response_message}",
      }

      rv = Gateway::Helpers::AcqResponse.new

      rv.approval_code = resp[:reference]
      rv.response_code = mock_rc
      rv.acq_response_code = resp[:response_code]
      rv.acq_response_message = resp[:response_message]
      rv.input_timeout = 90
      rv.fadeout_timeout = 30

      rv
    end

    def map_response_code options = {}
      default_rc = options.delete(:default) || ResponseCode::RC_PENDING

      # Drkaround to make assert_simple_autoreversal work with direct payment tests
      if @ot&.acq_amount == 7_676_76
        return ResponseCode::RC_DECLINED
      end

      case ctx.acq_request.amount
        when 70_00
          return ResponseCode::RC_APPROVED
        when 70_50, 7_676_76
          return ResponseCode::RC_DECLINED
        when 75_00
          return ResponseCode::RC_UNDERPAID_DECLINED
        else
          default_rc
      end
    end

    def generate_iban(size: 20, cc: 'DE', account: '')
      # Generate random account of size if it's not given
      account = (size - 4).times.map { TestableSecureRandom.rand(10) }.join if account.empty?

      # Return in iban format
      cc + iban_checksum(account, cc) + account
    end

    # Calculates the mandatory checksum of 3..4 characters in iban
    def iban_checksum(account, cc)
      # Converts letters to numbers according the iban rules, A=10..Z=35
      iban_to_num = "#{account}#{cc}00".upcase.chars.map { |d|
        d.match(/[A-Z]/) ? (d.ord - 55).to_s : d
      }.join.to_i

      # Calculate checksum with reverse modulo
      # This is answer to (iban_to_num + checksum) % 97 == 1
      checksum = ( 1 - iban_to_num ) % 97

      # Use leftpad to make it's size always 2
      checksum.to_s.rjust(2, '0')
    end

  end

  # just for testing
  class GwQrCodeSim2 < GwQrCodeSim
    Gateway::Registry.gateways.add('QrCodeSim2' => self)
  end

end
