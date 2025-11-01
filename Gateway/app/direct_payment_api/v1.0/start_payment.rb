module DirectPaymentApi::V10
  class StartPayment < ClientApi::V10::Base
    include Functional

    # ClientApi::V10::AuthorizeOrPurchase.call(ClientApi::V10::AuthorizeOrPurchase.mock_object)

    include ClientApi::V10::TransactionHelpers


    class Request < ClientApi::V10::Base::Request
      # Not sensitive:
      attribute? :amount,          Types::Coercible::Integer
      attribute? :currency,        Types::Coercible::Integer
      attribute? :systan, Types::Coercible::Integer
      attribute? :transaction_type, Types::String
      attribute? :qr_code_type,     Types::String
      attribute? :product, Types::String
      attribute? :created_at, Types::DateTime
    end

    def self.mock_purchase_object attrs = {}
      mock_object({transaction_type: 'purchase'}.merge(attrs))
    end

    def self.mock_object attrs = {}
      terminal = attrs.delete(:terminal)
      authenticity_token = attrs.delete(:authenticity_token) || terminal.try(:authenticity_token) || Terminal::TEST_AUTHENTICITY_TOKEN
      terminal ||= Terminal.find_by_authenticity_token(authenticity_token)
      test_case = attrs.delete(:case)
      currency = attrs.delete(:currency) || '840'

      mock = {
        authenticity_token: authenticity_token,
        terminal: terminal,
        application_version: '1.0 Blue Penguin',
        transaction_type: 'direct_payment',
        product: 'qrcode-sim',
        qr_code_type: 'none',
        amount: 10001,  # 10000 if you want a decline
        currency: currency,
        created_at: Time.now,
        systan: TestableSecureRandom.rand(10**6),
        random: TestableSecureRandom.base64,
        custom: { "foo" => 'bar'}
      }

      mock.merge!(attrs)

      mock
    end

    def prepare
      super

      ctx.trx = store_transaction :request,
        cc_brand: 'direct_payment', cc_issuer: request[:product]

      # store the trx reference for us, so the POS can access it in get-status
      ctx.trx.trx_uuid = trx_uuid = DirectPayment::TrxCache.store(ctx.trx)

      ctx.acq_request = Gateway::Helpers::AcqRequest.new(
        acquirer: acquirer_logid,
        tacq: tacq_logid,
        tid: tacq_tid,
        mid: tacq_mid,
        amount: trx.amount,
        currency: trx.currency,
        acq_amount: trx.acq_amount,
        acq_currency: trx.acq_currency,
        systan: trx.systan,
        reference_number: trx.reference_number,
        created_at: created_at,
        trx_uuid: trx_uuid,

        custom: request[:custom].try(:dup).try(:freeze) || Hash.new,
      )

      custom_attributes = JSON.parse(ctx.trx.custom_attributes_data)

      basic_field_validations!

      validation_error!(ResponseCode::RC_VALIDATION_ERROR, append: 'systan') unless systan.to_i > 0
      validation_error!(ResponseCode::RC_UNSUPPORTED_TRANSACTION_TYPE, append: "#{transaction_type}") unless transaction_type == 'direct_payment'
      validation_error!(ResponseCode::RC_DUPLICATE_TRANSACTION) if Transaction.where(terminal_id: terminal_id, batch_id: terminal_batch_id, systan: systan).where{ created_at > Time.now - Transaction::SYSTAN_TIMEOUT }.count > 1
      validation_error!(ResponseCode::RC_VALIDATION_ERROR, append: 'invalid notify_url') if custom_attributes.key?('notify_url') && !valid_url?(custom_attributes['notify_url'])

      gw_prepare! unless validation_error
    end

    def commit
      super
      gw_commit!
      ctx.trx = store_transaction :response, template: trx
      gw_rollback! if reversible_gateway_error?

      ctx.response = build_api_response
    end

    def rollback e
      super
      gw_rollback!
    end

    def on_error e = nil
      super e

      ctx.trx ||= store_transaction(:request, ignore_errors: true)
      ctx.trx = store_transaction(:response, template: trx, ignore_errors: true, response_code: error_response_code(e))

      ctx.response = build_api_response error: error_response_code(e)
    end


    private

    def build_api_response options = {}
      error = options.delete(:error)

      rc = error || acq_response.response_code || ResponseCode::RC_UNKNOWN_ERROR
      rv = {
        acquirer: acquirer_logid,
        tacq: tacq_logid,
        mid: tacq_mid,
        tid: tacq_tid,
        authenticity_token: request[:authenticity_token],
        systan: trx.systan,
        approval_code: trx.approval_code,
        reference_number: trx.reference_number,
        acquirer_response_code: trx.acq_response_code,
        acquirer_response_message: trx.acq_response_message,
        response_code: rc.response_code,
        response_message: rc.response_message,
        status: trx.status,
        transaction_type: trx.transaction_type,
        qr_text: acq_response.qr_text,
        custom: acq_response.custom_attributes,
        uuid: acq_request.trx_uuid,
        input_timeout: acq_response.input_timeout,
        fadeout_timeout: acq_response.fadeout_timeout,
      }

      if rc == ResponseCode::RC_GATEWAY_ERROR
        log_and_go do
          raise ClientApi::V10::GatewayError.new("transaction declined due to gateway error: " + acquirer_logid)
        end
      end

      if rc == ResponseCode::RC_UNDERPAID_DECLINED
        log_and_go do
          raise ClientApi::V10::GatewayError.new("transaction declined due to underpayment: " + acquirer_logid)
        end
      end

      if error
        rv.merge!({
          error: error.response_message,
        })
      end

      rv.merge!(trx_id: trx.id) if ::InfoSig.env?(:test)

      rv
    end

    def basic_field_validations!
      unless ['none', 'png', 'svg'].include?(request[:qr_code_type])
        validation_error!(ResponseCode::RC_VALIDATION_ERROR, append: 'qr_code_type is not on list')
      end
    end

    def valid_url?(url)
      return false if url.nil? || url.include?("<script")

      url_regexp = /^(http|https):\/\/[a-z0-9]+([\-\.]{1}[a-z0-9]+)*\.[a-z]{2,5}(:[0-9]{1,5})?(\/.*)?$/ix
      url =~ url_regexp ? true : false
    end

  end

end
