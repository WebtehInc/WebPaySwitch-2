module ClientApi::V10
  # Technical reversal most often happens when POS sends a transaction but there is no reply. Now POS is not sure if transaction actually executed or not. So, it send technical reversal to cancel the transaction
  class TechnicalReversal < ClientApi::V10::Base
    include Functional

    # ClientApi::V10::TechnicalReversal.new(ClientApi::V10::TechnicalReversal.mock_object(auth)).call

    include ClientApi::V10::TransactionHelpers

    delegate :store_saf_transaction, to: :transaction_store

    REVERSAL_REASONS = [ 'timeout', 'exception', 'emv', 'ecr', 'late_authorization', 'user_timeout', 'user_cancel', 'underpaid' ]

    class Request < ClientApi::V10::Base::Request
      include ClientApi::V10::TransactionHelpers::CardAttributes
      attribute? :systan, Types::Coercible::Integer
      attribute? :original_systan, Types::Coercible::Integer
      attribute? :transaction_type, Types::String
      attribute? :created_at, Types::DateTime
      attribute? :reversal_reason, Types::String
    end

    delegate :transaction_type, :created_at,
      to: :original_transaction, prefix: true, allow_nil: true

    delegate :amount, :currency,
      to: :original_transaction, prefix: false, allow_nil: true

    class Delayed
      include Functional
      include Backgroundable
      sidekiq_options lock: :until_and_while_executing

      def call template, attrs = {}
        template = template.with_indifferent_access
        request = {
          authenticity_token: template[:authenticity_token],
          application_version: 'executed by gateway',
          transaction_type: 'auto_reversal',
          original_systan: template[:systan],
          created_at: Time.now,
          reversal_reason: template[:reversal_reason] || 'exception',
          systan: -1,
          random: SecureRandom.base64
        }.merge(attrs)

        ClientApi::V10::TechnicalReversal[request, locally_originated: true]
      end

    end

    def self.mock_object attrs = {}
      t = attrs.delete(:t)
      t = t.trx if t.is_a?(Context)
      authenticity_token = t.try(:terminal).try(:authenticity_token) || Terminal::TEST_AUTHENTICITY_TOKEN

      card_logid = attrs.delete(:card_logid)

      mock = {
        authenticity_token: authenticity_token,
        terminal: Terminal.find_by_authenticity_token(authenticity_token),
        application_version: '1.0 Blue Penguin',
        transaction_type: 'technical_reversal',
        # we should not insert systan here, makes tests unrealistic
        original_systan: t.try(:systan) || 678686868687686,
        # original_systan: t.systan,
        created_at: Time.now,
        systan: rand(10**6),
        reversal_reason: 'exception',
        random: SecureRandom.base64
      }.merge(attrs)

      if card_logid
        mock.merge!(IssuedCard.find_by_logid(card_logid).attributes_for_transaction(mock, attrs))
      end


      mock
    end

    # call method definition is missing here, but it is present in Gateway/app/client_api/v1.0/base.rb
    # it will basically call init_ctx (generic) -> prepare -> commit


    def prepare
      super

      ctx.trx = store_saf_transaction :request, template: original_transaction

      ctx.acq_request = Gateway::Helpers::AcqRequest.new(
        acquirer: acquirer_logid,
        tid: tacq_tid,
        mid: tacq_mid,
        created_at: created_at,
        pan: ctx.request[:pan],
        emv_data: ctx.request[:emv_data],
        track2: ctx.request[:track2],
        expiration_date: ctx.request[:expiration_date],
        card_data_entry: ctx.request[:card_data_entry],
        cardholder_authentication: ctx.request[:cardholder_authentication],
        pos_entry_mode: ctx.request[:pos_entry_mode],

        original_transaction: original_transaction
      )
      validate!
      defend_against_late_authorization if !original_transaction && !locally_originated
      gw_prepare!
    end

    def commit
      super

      mark_original_transaction_as_reversed!
      begin
        gw_commit!
      rescue AcquirerLink::NoActiveLinks
        TechnicalReversal::Delayed.perform_async(ctx.request)
        ctx.acq_response.response_code = ResponseCode::RC_APPROVED
      end
      ctx.trx = store_saf_transaction :response, template: trx
      @saf_response_stored = true

      # if transaction which didn't pass validation has gateway nil, we have to approve reversal
      ctx.trx.status = "approved" if original_transaction.gateway.nil?

      unless ['approved', 'pending'].include?(ctx.trx.status)
        if locally_originated
          raise ClientApi::V10::IllegalDecline.new("reversals should be approved")

          # this "else rollback" is a bad idea, it will cause us to tell the POS that the techrev
          # is declined and we're still going to do our damn best to approve it in the background,
          # meaning we will often approve it in the end.
          #
          # else
          #   gw_rollback!

        end
      end

      ctx.response = build_api_response
    end

    def rollback e
      super
      gw_rollback! unless locally_originated
    end

    def on_error e = nil
      super e

      ctx.trx ||= store_saf_transaction(:request, template: original_transaction, ignore_errors: true)
      unless @saf_response_stored
        ctx.trx = store_saf_transaction(:response, template: trx, ignore_errors: true, response_code: error_response_code(e))
      end

      ctx.response = build_api_response error: error_response_code(e)

      if locally_originated && e.is_a?(Exception)
        raise e
      else
        ctx.response = build_api_response error: error_response_code(e)
      end
    end


    private

    # this is called from transaction_helpers.rb:init_ctx, and it is loaded in ctx.template_transaction
    def calculate_template_transaction
      InfoSwitch.log.debug "Entering calculate_template_transaction"
      @should_have_template_transaction = true
      if terminal_transactions_dataset
        InfoSwitch.log.debug "Searching for original transaction for original_systan #{request[:original_systan]}"
        candidates = terminal_transactions_dataset.
          where(:systan => request[:original_systan]).
          where{ client_created_at > Time.now - Transaction::SYSTAN_TIMEOUT }.
          order_by(:id)

        # If we're receiving a tech-reversal from the POS, make sure we have
        # a response to reverse or otherwise variants of https://github.com/info-sig/InfoSwitch/issues/202
        # will happen.
        #
        # If the reversal is not matched by the response, a background job should
        # be scheduled  in the future to try again (5 mins generally)
        #
        # candidates = candidates.where(direction: 'response') unless locally_originated
        #
        # BUT.... we're not doing this yet, the scenario in question afaik never happened
        # and the bank in question is retarded (demanding all RCs to be approved, and then
        # returning "Issuer or Switch is inoperative" to a reversal and not reversing
        # the transaction on their end)

        last_candidate = candidates.last
        last_candidate
      end
    end

    def mark_original_transaction_as_reversed!
      Transaction.mark_reversed! terminal_id, request[:original_systan]
    end

    def validate!
      if locally_originated
        validation_error!(ResponseCode::RC_UNSUPPORTED_TRANSACTION_TYPE, append: transaction_type) unless transaction_type == 'auto_reversal'
      else
        validation_error!(ResponseCode::RC_UNSUPPORTED_TRANSACTION_TYPE, append: transaction_type) unless transaction_type == 'technical_reversal'
      end

      validation_error!(ResponseCode::RC_TRANSACTION_NOT_FOUND) unless original_transaction
      validation_error!(ResponseCode::RC_VALIDATION_ERROR, append: "reversal reason") unless REVERSAL_REASONS.include?(request[:reversal_reason])
    end

    def build_api_response options = {}
      error = options.delete(:error)

      forced_response_code = forced_status = nil
      if InfoSwitch.development_system? && ENV['FORCE_REVERSAL_RESPONSE_CODE']
        forced_response_code = ENV['FORCE_REVERSAL_RESPONSE_CODE']
        forced_status = forced_response_code == '0000' ? 'approved' : 'declined'
      end

      rc = error || acq_response.response_code || ResponseCode::RC_UNKNOWN_ERROR

      acq_response_code = trx.acq_response_code || '00'

      rv = {
        acquirer: acquirer_logid,
        mid: tacq_mid,
        tid: tacq_tid,
        authenticity_token: request[:authenticity_token],
        systan: trx.systan,
        approval_code: trx.approval_code, # What to set for approval code?
        reference_number: trx.reference_number,
        acquirer_response_code: acq_response_code,
        acquirer_response_message: trx.acq_response_message,
        response_code: forced_response_code || rc.response_code,
        response_message: rc.response_message,
        status: forced_status || trx.status,
        transaction_type: trx.transaction_type
      }

      rv.merge!(dcc_response_fields)

      if rc == ResponseCode::RC_TRANSACTION_NOT_FOUND
        rv.merge!(
          :response_code => '0000',
          :status => 'approved'
        )
      end

      if error
        rv.merge!({
          error: error.response_message,
        })
      end

      rv.merge!(trx_id: trx.id) if ::InfoSig.env?(:test)

      rv
    end

    def original_transaction
      template_transaction
    end

    # https://github.com/info-sig/InfoSwitch/issues/202
    def defend_against_late_authorization
      return nil unless terminal
      return nil unless request

      techrev_request = {
        authenticity_token: request[:authenticity_token],
        application_version: 'executed by gateway',
        reversal_reason: 'late_authorization',
        systan: request[:original_systan],
      }

      ClientApi::V10::TechnicalReversal::Delayed.perform_in(5.minutes, techrev_request)
    end

  end

end
