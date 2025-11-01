class Transaction
  class FaradayNotifierJob
    include Functional
    include Backgroundable

    class FailedHttpResponseError < RuntimeError; end

    def call trx_resolvable, options = {}
      transaction = Transaction.resolve(trx_resolvable) || raise("Couldn't find Transaction")
      options = options.with_indifferent_access
      body = build_request_body(transaction).to_json
      url = options.delete(:url)
      authorization_header = Signature::TerminalHmacSignature[body, url]

      response = Transporter::FaradayHttp[
        url,
        headers: {"Content-Type": 'application/json', "Accepts": 'application/json', "Authorization": authorization_header},
        body: body
      ]
      raise FailedHttpResponseError, "Host #{url} returned HTTP code: #{response[:status]}" unless (200...300).include? response[:status]

      response
    end

    private

    def build_request_body transaction
      # whitelisted custom attributes items
      custom_attributes = transaction.custom_attributes.to_h
        .slice(
         :request_custom_attributes,
         :response_custom_attributes,
         :acq_request_custom_attributes,
         :acq_response_custom_attributes
       )

      {
        mid: transaction.mid,
        tid: transaction.tid,

        acquirer: transaction.acquirer&.logid,
        acq_mid: transaction.acq_mid,
        acq_tid: transaction.acq_tid,
        acq_response_code: transaction.acq_response_code,
        acq_response_message: transaction.acq_response_message,

        tacq: transaction.terminal_acquiring_account&.logid,

        terminal_authenticity_token: transaction.terminal&.authenticity_token,
        systan: transaction.systan,
        approval_code: transaction.approval_code,
        reference_number: transaction.reference_number,
        response_code: transaction.response_code,
        response_message: transaction.response_message,
        status: transaction.status,
        transaction_type: transaction.transaction_type,
        masked_pan: transaction.masked_pan,
        created_at: transaction.created_at,
        # emv_data: transaction.sensitive_data[:emv_data], We don't want to share sensitive data for now
        expiry_date: transaction.expiration_date,
        custom: custom_attributes
      }
    end
  end
end
