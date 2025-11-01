module DirectPayment
  class NotifyUrlJob
    include Functional
    include Backgroundable
    include ValidationRaisable

    class FailedHttpResponseError < RuntimeError; end

    def call url, trx_resolvable
      body = build_notify_response(trx_resolvable).to_json
      authorization_header = Signature::TerminalHmacSignature[body, url]

      response = Transporter::FaradayHttp[
        url,
        headers: {"Content-Type": 'application/json', "Accepts": 'application/json', 'Authorization': authorization_header},
        body: body
      ]
      raise FailedHttpResponseError, "Host #{url} returned HTTP code: #{response[:status]}" unless (200...300).include? response[:status]

      response
    end

    private


    def build_notify_response trx_resolvable
      trx = Transaction.resolve(trx_resolvable)
      authenticity_token = Terminal.find(trx.terminal_id).first.authenticity_token
      {
        acquirer: Acquirer.where(id: trx.acquirer_id).first.logid,
        tacq: trx.tacq_batch_id,
        mid: trx.mid,
        tid: trx.tid,
        authenticity_token: authenticity_token,
        systan: trx.systan,
        approval_code: trx.approval_code,
        reference_number: trx.reference_number,
        acquirer_response_code: trx.acq_response_code,
        acquirer_response_message: trx.acq_response_message,
        response_code: trx.response_code,
        response_message: trx.response_message,
        status: trx.status,
        transaction_type: trx.transaction_type,
        qr_text: trx.qr_text,
        custom: JSON.parse(trx.custom_attributes_data)["acq_response_custom_attributes"],
        uuid: trx.trx_uuid,
        trx_id: trx.id
      }
    end
  end
end
