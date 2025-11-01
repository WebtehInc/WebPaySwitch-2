module ClientApi::V10

  module TransactionCommandsHelpers

    extend ActiveSupport::Concern
    include TransactionHelpers

    class Request < ClientApi::V10::Base::Request
      # Not sensitive:
      attribute? :amount, Types::Coercible::Integer
      attribute? :currency, Types::Coercible::Integer
      attribute? :systan, Types::Coercible::Integer
      attribute? :original_rrn, Types::Coercible::Integer
      attribute? :transaction_type, String
      attribute? :created_at, Types::DateTime

      # Offline transactions
      attribute? :offline, Types::Bool
      attribute? :approval_code, Types::String
      attribute? :input_method, Types::String
    end


    included do
      delegate :currency, :transaction_type, :created_at, :pan,
        to: :original_auth, prefix: :original_auth, allow_nil: true

      delegate :approved_authorization_or_purchase_response,
        to: :trx_history, prefix: true, allow_nil: true

    end

    def prepare
      super

      ctx.trx = store_transaction :request, template: original_auth

      ctx.acq_request = Gateway::Helpers::AcqRequest.new(
        acquirer: acquirer_logid,
        tid: tacq_tid,
        mid: tacq_mid,
        amount: trx.amount,
        currency: trx.currency,
        acq_amount: trx.acq_amount,
        acq_currency: trx.acq_currency,
        systan: trx.systan,
        created_at: trx.with_client_tz(trx.created_at),

        pan: request[:pan],
        pin_block: request[:pin_block],
        pin_block_format: request[:pin_block_format],
        expiration_date: trx.expiration_date,
        track2: request[:track2],
        emv_data: request[:emv_data],
        pos_entry_mode: request[:pos_entry_mode],

        offline: request[:offline],
        approval_code: request[:approval_code],

        original_transaction: original_auth
      )

      validate!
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

      ctx.trx ||= store_transaction(:request, template: original_auth, ignore_errors: true)
      ctx.trx = store_transaction(:response, template: trx, ignore_errors: true, response_code: error_response_code(e))

      ctx.response = build_api_response error: error_response_code(e)
    end


    private

    def calculate_template_transaction
      throw "IMPLEMENT IN CHILD CLASS"
    end

    def original_auth
      template_transaction
    end

    def trx_history
      trx_query = Transaction.where(reference_number: ctx.request[:original_rrn], merchant_id: terminal.merchant_id)
      @trx_history ||=
        if ctx.request[:input_method] == 'ecr'
          trx_query.first.try(:history)
        elsif ctx.request[:approval_code].present? && !ctx.request[:offline]
          trx_query.where(approval_code: ctx.request[:approval_code]).first.try(:history)
        elsif terminal_transactions_dataset
          terminal_transactions_dataset.where(:reference_number => request[:original_rrn]).first.try(:history)
        end
    end

    def build_api_response options = {}
      error = options.delete(:error)

      rc = error || acq_response.response_code || ResponseCode::RC_UNKNOWN_ERROR

      rv = {
        acquirer: acquirer_logid,
        mid: tacq_mid,
        tid: tacq_tid,
        authenticity_token: request[:authenticity_token],
        systan: trx.systan,
        approval_code: trx.approval_code,
        emv_data: acq_response.emv_data.try(:slice, *AuthorizeOrPurchase::NECESSARY_EMV_RESPONSE_FIELDS), # we do an exception here to prevent a decryption process
        reference_number: trx.reference_number,
        acquirer_response_code: trx.acq_response_code,
        acquirer_response_message: trx.acq_response_message,
        response_code: rc.response_code,
        response_message: rc.response_message,
        status: trx.status,
        transaction_type: trx.transaction_type
      }

      rv.merge!(dcc_response_fields)

      if error
        rv.merge!({
          error: error.response_message,
        })
      end

      rv.merge!(trx_id: trx.id) if ::InfoSig.env?(:test)

      rv
    end

  end

end
