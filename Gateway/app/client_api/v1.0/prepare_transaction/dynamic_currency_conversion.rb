module ClientApi::V10

  class ClientApi::V10::DynamicCurrencyConversion < ClientApi::V10::Base

    # ClientApi::V10::DynamicCurrencyConversion.call(ClientApi::V10::PrepareTransaction.mock_object)

    include ClientApi::V10::TransactionHelpers

    class Request < ClientApi::V10::Base::Request
      # Not sensitive:
      attribute? :amount,          Types::Coercible::Integer
      attribute? :card_data_entry, Types::String
      attribute? :cardholder_authentication, Types::String
      attribute? :pos_entry_mode, Types::String
      attribute? :currency,        Types::Coercible::Integer
      attribute? :expiration_date, Types::String
      attribute? :systan, Types::Coercible::Integer
      attribute? :transaction_type, Types::String
      attribute? :exp_transaction_type, Types::String
      attribute? :created_at, Types::DateTime

      attribute? :dcc, Types::Bool

      # Sensitive:
      attribute? :pan,    Types::String
      attribute? :track2, Types::String
    end

    def prepare
      super

      if dcc_requested?
        request[:transaction_type] = 'dcc' # hack :-/
        ctx.trx = store_transaction :request

        ctx.acq_request = Gateway::Helpers::AcqRequest.new(
          acquirer: acquirer_logid,
          tid: tacq_tid,
          mid: tacq_mid,
          transaction_type: 'dcc',
          pan: request[:pan],
          track2: request[:track2],
          amount: trx.amount,
          currency: trx.currency,
          created_at: trx.with_client_tz(trx.created_at),
          expiration_date: trx.expiration_date,
          pos_entry_mode: trx.pos_entry_mode,

          custom: request[:custom].try(:dup).try(:freeze) || Hash.new,
        )
      end

      validation_error!(ResponseCode::RC_UNSUPPORTED_EXPECTED_TRANSACTION_TYPE, append: "#{request[:exp_transaction_type]}") unless request[:exp_transaction_type] == 'authorize' || request[:exp_transaction_type] == 'purchase'
      validation_error!(ResponseCode::RC_VALIDATION_ERROR, append: 'PAN') if !ctx.cc_helper.try(:valid?) # if trx.card_data_entry == 'keyed' && !ctx.cc_helper.try(:valid?)

      dcc_gw_prepare!
    end

    def commit
      super

      if dcc_requested?
        dcc_gw_commit!
        ctx.trx = store_transaction :response, template: trx
      end

      ctx.response = build_api_response
    end

    def on_error e = nil
      super e

      if dcc_requested?
        ctx.trx ||= store_transaction(:request, ignore_errors: true)
        ctx.trx = store_transaction(:response, template: trx, ignore_errors: true)

        trx.status           = 'declined'
        trx.response_code    = error_code(e)
        trx.response_message = error_message(e)

        trx.save_changes
      end

      ctx.response = build_api_response error: error_message(e)
    end


    private

    def build_api_response options = {}
      error = options.delete(:error)

      rv = {
        acquirer: acquirer_logid,
        mid: tacq_mid,
        tid: tacq_tid,
        authenticity_token: request[:authenticity_token],
        systan: request[:systan],
        reference_number: trx.reference_number,
        approval_code: trx.approval_code,
        acquirer_response_code: trx.acq_response_code,
        response_code: trx.response_code,
        response_message: trx.response_message,
        status: trx.status,
        transaction_type: trx.transaction_type,
      }.merge(dcc_response_fields)

      if error
        rv.merge!({
          error: error,
        })
      end

      rv.merge!(trx_id: trx.id) if ::InfoSig.env?(:test)

      rv
    end

    def dcc_requested?
      request[:dcc] && ctx.dcc_gw
    end

  end

end
