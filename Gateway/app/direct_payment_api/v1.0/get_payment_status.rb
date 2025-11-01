module DirectPaymentApi::V10
  class GetPaymentStatus

    include Functional
    include ValidationRaisable


    def self.mock_object options = {}
      start_payment_rv = options.delete(:start_payment_rv)

      uuid ||= start_payment_rv[:uuid] if start_payment_rv
      uuid ||= options[:uuid] || throw('supply :uuid')

      {
        uuid: uuid
      }
    end

    def call request
      ApiHelper::Wrapper.call(self.class, request, nolog: true){|ctx| __call(ctx)}
    end


    private

    def __call ctx
      request = ctx[:request]
      t_id = DirectPayment::TrxCache.fetch(request[:uuid]) ||
        validation_error('Invalid UUID or expired reference')
      t_version = Transaction.where(id: t_id).max(:version)

      response = CACHE.fetch("GetPaymentStatus/trx/#{t_id}-#{t_version}") do
        t = Transaction[t_id] || raise('Transaction not found')

        {
          systan: t.systan,
          approval_code: t.approval_code,
          reference_number: t.reference_number,
          acquirer_response_code: t.acq_response_code,
          acquirer_response_message: t.acq_response_message,
          response_code: t.response_code,
          response_message: t.response_message,
          status: t.status,
          transaction_type: t.transaction_type,
          custom: t.custom_attributes[:acq_response_custom_attributes],
        }.
            to_json
      end

      ctx[:response] = JSON.parse(response)

      ctx
    end

  end
end
