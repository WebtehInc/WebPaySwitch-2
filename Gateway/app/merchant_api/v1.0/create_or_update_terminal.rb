module MerchantApi::V10
  class CreateOrUpdateTerminal
    include Functional
    include ValidationRaisable


    def self.mock_object options = {}
      ClientApplicationVersion.create_mock

      tacqs = options.delete(:tacqs)
      mock_tacq_logids = options.delete(:mock_tacq_logids) || ['xml-sim']

      rv = {
        authenticity_token: 'authenticity token 1234',
        name: 'some-name',
        mid: 'some-mid',
        tid: 'some-tid',
        secret: 'secret1234',
        load_balancer: 'DummyBalancer',
        default_acquirer_logid: 'xml-sim',
        installment_options: 'DummyInstallments',
        attended: true,
        debug: false,
        location_indicator: 'merchant', # 'merchant', 'off-merchant', 'cardholder'
        terminal_status: 'active',                 # active, inactive
        random: SecureRandom.base64
      }

      rv.merge!(options)

      unless tacqs
        tacqs = {}

        mock_tacq_logids.each do |mock_tacq_logid|
          mock_tacq = {
            acquirer_logid: rv[:default_acquirer_logid],
            tid: '3141592',
            mid: '31415926535898',
            name: 'XML-SIM Test Shop',
            city: 'Zagreb',
            address: 'Otherstreet 14',
            country: 'HR',
            mcc: '5411',
            postal_code: '1000',
            status: 'active'
          }
          tacqs[mock_tacq_logid] = mock_tacq
        end


      end

      rv.merge!(tacqs: tacqs)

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
      ctx.terminal = @t = m.terminals_dataset.find_by_authenticity_token(request['authenticity_token']) || terminal_factory
      @terminal_parameters = t.terminal_parameters.merge(request['terminal_parameters'] || {})
      @simulate = request[:simulate]

      ctx.request[:random] || validation_error('random must be present')

      updated_tacqs = {}
      rv = {}

      DB.transaction do
        rv_status = t.new? ? 'created' : 'updated'

        if request['generate_tmk']
          setup_tmk
        end

        create_or_update_terminal

        request_tacqs = request['tacqs'] || {}
        request_tacqs.is_a?(Hash) || validation_error('tacqs must be a hash')
        updated_tacqs = Hash[request_tacqs.map{ |logid, request_tacq| [logid, create_or_update_terminal_acquiring_account(logid, request_tacq)] }]

        rv = ShowTerminal[
          merchant: @m,
          authenticity_token: t.authenticity_token,
          random: SecureRandom.hex
        ][:response]
        rv[:status] = rv_status

        rv[:tacqs].each do |logid, tacq|
          rv[:tacqs][logid][:status] = updated_tacqs.dig(logid, :status) || 'no-change'
        end

        if request['generate_tmk']
          rv.merge!(
            tmk: terminal_parameters['pos_tmk'],
            tmk_kcv: t.key(:tmk).kcv,
          )
        end

        raise Sequel::Rollback if @simulate
      end

      ctx[:response] = rv
      ctx
    end

    def create_or_update_terminal
      Terminal::LOCATION_INDICATORS.include?(request['location_indicator']) ||
        validation_error('location_indicator is wrong')
      Terminal::STATUSES.include?(request['terminal_status']) ||
        validation_error('terminal_status is wrong')

      validate_acq_logid request['default_acquirer_logid'] if request['default_acquirer_logid']

      Gateway::Registry.trx_balancers.resolve(request['load_balancer'], allow_nil: true) || validation_error('invalid load_balancer')
      Gateway::Registry.installment_options.resolve(request['installment_options'], allow_nil: true) || validation_error('invalid installment_options')

      new_terminal_attrs = {
        authenticity_token: request['authenticity_token'] || validation_error('authenticity_token missing'),
        secret: request['secret'] || validation_error('secret is missing'),

        name: request['name'],
        tid: request['tid'],
        mid: request['mid'],

        terminal_parameters: terminal_parameters,

        load_balancer: request['load_balancer'],
        default_acquirer_logid: request['default_acquirer_logid'],
        installment_options: request['installment_options'],

        attended: request['attended'],
        debug: request['debug'],

        location_indicator: request['location_indicator'] || validation_error('location indicator is missing'),

        status: request['terminal_status'] || validation_error('terminal_status is missing'),

        parameter_version_host: t.parameter_version_host.to_i + 1,
      }
      t.set(new_terminal_attrs)
      log_changes(t)
      t.save_changes
    end

    def terminal_factory
      t = Terminal.new(
        merchant_id: @m.id
      )

      t
    end

    def create_or_update_terminal_acquiring_account logid, r_tacq
      validate_acq_logid r_tacq['acquirer_logid']
      acq = Acquirer.find_by_logid(r_tacq['acquirer_logid'])

      tacq = t.get_tacq_for_logid(logid) ||
        TerminalAcquiringAccount.new(
          merchant_id: t.merchant_id,
          terminal_id: t.id,
          acquirer_id: acq.id,
          logid: logid,
        )

      set_unless_missing = lambda{ |attr| r_tacq[attr] || validation_error("tacq #{logid}: #{attr} is missing") }
      r_tacq['tacq_status'] = r_tacq['status'] if r_tacq['status']

      tacq_rv = {
        logid: logid,
        tid: set_unless_missing['tid'],
        mid: set_unless_missing['mid'],
        name: set_unless_missing['name'],
        city: set_unless_missing['city'],
        address: set_unless_missing['address'],
        country: set_unless_missing['country'],
        mcc: set_unless_missing['mcc'],
        postal_code: set_unless_missing['postal_code'],
        status: set_unless_missing['tacq_status']
      }
      tacq.set(tacq_rv)

      tacq_rv[:tacq_status] = tacq_rv[:status]
      tacq_rv[:status] = tacq.new? ? 'created' : 'updated'

      tid_uniqueness_scope = TerminalAcquiringAccount.
        where(tid: tacq_rv[:tid], acquirer_id: acq.id).exclude(status: 'inactive')
      tid_uniqueness_scope = tid_uniqueness_scope.exclude(id: tacq.id) if tacq.id
      duplicate_tid_mid = tid_uniqueness_scope.all
      validation_error("duplicate tid for acquirer on tacqs: #{duplicate_tid_mid.map{|tacq| tacq.values.slice(:id, :terminal_id, :logid, :name)}}") if tid_uniqueness_scope.count > 0

      log_changes(tacq)
      tacq.save_changes

      if r_tacq['force_batch_id']
        batch_id = r_tacq['force_batch_id'].to_i

        validation_error("batch_id can not be forced to <= #{tacq.batch_id.to_i}") if batch_id <= tacq.batch_id.to_i

        open_trxs_count = t.unsettled_transactions.count
        validation_error("terminal batch can not be updated, there are #{open_trxs_count} unsettled transactions") if open_trxs_count > 0
        unless @simulate
          tacq.set(batch_id: batch_id)
          log_changes(tacq)
          tacq.save_changes

          @t.refresh # to make sure the terminal is aware of any changes to the tacqs
          @t.settle!
        end

        tacq_rv[:batch_id] = batch_id
      end


      tacq_rv
    end

    def validate_acq_logid acq_logid
      Acquirer.find_by_logid(acq_logid) || validation_error("can't find acquirer with logid #{acq_logid}")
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
      }
    end

    def setup_tmk
      crypto = Gateway::Crypto.new
      validation_error('transport-key is missing') unless request[:transport_key]
      tmk = crypto.generate_keys_for_export(our_key: Gateway::Crypto.default_tmk_key_label, their_key: request[:transport_key])

      t.save_changes # necessary for set_key to pass
      t.set_key(:tmk, value: tmk[:our], kcv: tmk[:kcv], audit: !@simulate)
      terminal_parameters['pos_tmk'] = tmk[:their]
      terminal_parameters['pos_transport_key'] = request[:transport_key]
    end

    def log_changes obj
      return if @simulate
      obj.save_changes_and_log(whodunnit: "MerchantApi::V10::CreateOrUpdateTerminal merchant_id: #{request[:merchant].id}")
    end

  end
end
