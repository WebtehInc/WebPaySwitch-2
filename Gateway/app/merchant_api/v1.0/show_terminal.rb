module MerchantApi::V10
  class ShowTerminal
    include Functional
    include ValidationRaisable


    def self.mock_object options = {}
      rv = {
        authenticity_token: 'authenticity token 1234',
        random: SecureRandom.base64
      }
      rv.merge!(options)

      rv
    end


    attr_reader :m, :t, :request, :terminal_parameters

    def call request
      ApiHelper::Wrapper.call(self.class, request){|ctx| __call(ctx)}
    end



    private

    def __call ctx
      @request = ctx.request
      ctx.merchant = @m = request[:merchant]
      ctx.terminal = @t = m.terminals_dataset.find_by_authenticity_token(request['authenticity_token']) ||
        validation_error('no such terminal')
      @terminal_parameters = t.terminal_parameters

      ctx.request[:random] || validation_error('random must be present')

      rv = {
        terminal_id: t.id,
        authenticity_token: t.authenticity_token,
        secret: t.secret,

        name: t.name,
        tid: t.tid,
        mid: t.mid,

        terminal_parameters: t.terminal_parameters.except('pos_tmk'),

        load_balancer: t.load_balancer,
        default_acquirer_logid: t.default_acquirer_logid,
        installment_options: t.installment_options,
        attended: t.attended,
        debug: t.debug,
        location_indicator: t.location_indicator,

        terminal_status: t.status,

        created_at: t.created_at,
        updated_at: t.updated_at,

        version: t.parameter_version_host
      }

      rv[:tacqs] = Hash[
        t.terminal_acquiring_accounts_dataset.map do |tacq|
          tacq_rv = tacq_to_response(tacq)
          tacq_rv[:tacq_status] = tacq_rv[:status] # heh
          [tacq.logid, tacq_rv]
        end
      ]

      ctx[:response] = rv
      ctx
    end

    def tacq_to_response tacq
      acq = tacq.acquirer
      {
        logid: tacq.logid,

        acquirer_logid: acq.logid,
        tid: tacq.tid,
        mid: tacq.mid,

        name: tacq.name,
        city: tacq.city,
        address: tacq.address,
        country: tacq.country,
        mcc: tacq.mcc,
        postal_code: tacq.postal_code,

        status: tacq.status,

        created_at: tacq.created_at,
        updated_at: tacq.updated_at
      }.
          with_indifferent_access
    end

  end
end
