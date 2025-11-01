module DirectPaymentApi::V10
  class DirectPaymentCallbackRunner
    include Functional
    include ValidationRaisable


    def call acquirer_logid, request, options = {}
      ctx = ApiHelper::Wrapper.call(self.class, request, options){|ctx| __call(acquirer_logid, ctx, options)}
      ctx[:response] = ctx[:response].to_json unless ctx[:response].is_a?(String)
      ctx
    end


    private

    def __call acquirer_logid, ctx, options = {}
      request = ctx[:request]
      acquirer = Acquirer.find_by_logid(acquirer_logid) || validation_error('Invalid acquirer')

      gw_ctx = ClientApi::V10::Context.new
      gw = acquirer.gateway_factory(gw_ctx)

      gw.process_callback(request, options = {})

      validation_error 'Not permitted: invalid acquirer' unless gw_ctx[:trx].acquirer_id == acquirer.id

      acq_response = gw_ctx[:acq_response] || {}
      rc = acq_response[:response_code] || ResponseCode::RC_UNKNOWN_ERROR

      acq_response_custom_attributes = acq_response[:custom_attributes] || {}
      gw_ctx[:trx].custom_attributes[:acq_response_custom_attributes].merge!(acq_response_custom_attributes)
      trx_update = {
        response_code: rc.response_code,
        response_message: rc.response_message,
        status: rc.status,
        acq_response_code: acq_response[:acq_response_code],
        acq_response_message: acq_response[:acq_response_message],
        approval_code: acq_response[:approval_code],
        custom_attributes: gw_ctx[:trx].custom_attributes
      }.
        filter{|k, v| v.present?}

      gw_ctx[:trx].persist_custom_data!
      gw_ctx[:trx].update(trx_update)

      gw_ctx[:trx].redis_archive_push
      ctx[:env][:trx] = gw_ctx[:trx]
      ctx[:env][:trx_update] = trx_update
      ctx[:response] = gw_ctx[:response]
      url = JSON.parse(gw_ctx.trx.custom_attributes_data)["notify_url"]

      # ctx[:response] is actually a string that is intended for the consumption of the callbacking server -
      # ie if a server needs us to render an XML, a JSON etc with status approved, or "OK" or whatever
      # so in most cases build_notify_response will result in the same string -
      # but because of the above consideration we can't just send ctx[:response]
      DirectPayment::NotifyUrlJob.perform_async(url, gw_ctx[:trx].id) unless url.nil?
      ctx

    rescue Exception => e
      gw&.rollback if gw_ctx[:api_call_sent]
      raise e
    end
  end
end
