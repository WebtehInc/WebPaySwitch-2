module Girasol
  class CreateOrUpdateWebpayTerminal
    include Functional
    include ValidationRaisable

    attr_accessor :t, :request, :rv, :terminal_parameters, :m
    attr_accessor :crypto, :tmk

    MERCHANT_NAME = 'Girasol Webpay POS'
    MIDS = ['Terminal', 'NFCWriter']


    def self.create_mock_terminal options = {}
      ClientApplicationVersion.create_mock

      rv = self[mock_request({mid: 'Terminal'}.merge(options))]
      raise ArgumentError.new(rv[:response][:error]) if rv.dig(:response, :error)
      terminal_id = rv.dig(:response, :terminal_id) || raise(ArgumentError.new("expected a terminal id in #{rv.inspect}"))
      Terminal[terminal_id]
    end

    def self.mock_request options = {}
      tacqs = options.delete(:tacqs)

      rv = {
        authenticity_token: 'authenticity token 1234',
        mid: MIDS.sample,
        secret: 'secret1234',
        load_balancer: 'Girasol::WebpayPos',
        default_acquirer_logid: 'xml-sim',
        attended: true,
        debug: false,
        location_indicator: 'merchant', # 'merchant', 'off-merchant', 'cardholder'
        status: 'active',               # active, inactive
      }

      rv.merge!(options)

      unless tacqs
        mock_tacq = {
          acquirer_logid: rv[:default_acquirer_logid],
          tid: '3141592',
          mid: '31415926535898',
          name: 'XML-SIM Test Shop',
          city: 'Oranjestad',
          address: 'Otrobanda 3141',
          country: 'AW',
          mcc: '5411',
          postal_code: '0000',
          status: 'active'
        }

        t = Terminal.find_by_authenticity_token(rv[:authenticity_token])
        if t
          mock_tacq.merge!(id: t.get_active_tacq_for_acq_logid_with_link_check(rv[:default_acquirer_logid]).id)
        end

        tacqs = [mock_tacq]
      end

      rv.merge!(tacqs: tacqs)

      rv
    end

    def call request
      @rv = {}
      request = request.with_indifferent_access
      @request = request

      @m ||= Merchant.where(name: MERCHANT_NAME).last || Merchant.create(name: MERCHANT_NAME)
      @t = Terminal.find_by_authenticity_token(request['authenticity_token']) || terminal_factory
      @terminal_parameters = t.terminal_parameters.merge(request['terminal_parameters'] || {})

      DB.transaction do
        rv['result'] = t.new? ? 'created' : 'updated'

        if t.new? || request['regenerate_tmk']
          setup_tmk
        end

        create_or_update_terminal

        request_tacqs = request['tacqs'] || []
        updated_tacqs = request_tacqs.map{ |request_tacq| create_or_update_terminal_acquiring_account(request_tacq) }
      end

      rv.merge!(
        merchant_id: @m.id,
        merchant_name: @m.name,

        terminal_id: t.id,
        authenticity_token: t.authenticity_token,

        terminal_parameters: t.terminal_parameters,

        load_balancer: t.load_balancer,
        default_acquirer_logid: t.default_acquirer_logid,

        tmk: terminal_parameters['pos_tmk'],
        tmk_kcv: t.key(:tmk).kcv,

        status: t.status,

        created_at: t.created_at,
        updated_at: t.updated_at,

        version: t.parameter_version_host
      )

      rv[:tacqs] = t.terminal_acquiring_accounts_dataset.
        map{ |tacq| tacq_to_response(tacq) }

      {
        response: rv
      }
    rescue ValidationRaisable::ValidationError => e
      rv = {
        result: 'invalid-request',
        error: e.message
      }

      {
        response: rv
      }
    end


    private

    def terminal_factory
      t = Terminal.new(
        merchant_id: @m.id
      )

      t
    end

    def setup_tmk
      @crypto = Gateway::Crypto.new
      @tmk = crypto.generate_keys_for_export(our_key: Gateway::Crypto.default_tmk_key_label, their_key: resolve_transport_key)

      t.save_changes # necessary for set_key to pass
      t.set_key(:tmk, value: tmk[:our], kcv: tmk[:kcv])
      terminal_parameters['pos_tmk'] = tmk[:their]
    end

    def create_or_update_terminal
      Terminal::LOCATION_INDICATORS.include?(request['location_indicator']) ||
        validation_error('location_indicator is wrong')
      Terminal::STATUSES.include?(request['status']) ||
        validation_error('status is wrong')

      new_terminal_attrs = {
        authenticity_token: request['authenticity_token'] || validation_error('authenticity_token missing'),
        secret: request['secret'] || validation_error('secret is missing'),

        name: request['name'],
        tid: request['tid'],
        mid: request['mid'],

        terminal_parameters: terminal_parameters,

        load_balancer: request['load_balancer'] || 'Girasol::WebpayPos',
        default_acquirer_logid: request['default_acquirer_logid'] || Girasol::DEFAULT_ACQUIRER_LOGID,

        attended: request['attended'],
        debug: request['debug'],

        location_indicator: request['location_indicator'] || validation_error('location indicator is missing'),

        status: request['status'],

        parameter_version_host: t.parameter_version_host.to_i + 1,
      }
      t.update(new_terminal_attrs)
    end

    def create_or_update_terminal_acquiring_account r_tacq
      acq_logid = r_tacq['acquirer_logid']
      acq = Acquirer.find_by_logid(acq_logid) || validation_error("can't find acquirer with logid #{acq_logid}")

      tacq_id = r_tacq['id']

      if tacq_id
        tacq = t.terminal_acquiring_accounts_dataset[tacq_id] || validation_error("tacq with this id doesn't belong to this terminal")
      else
        tacq = TerminalAcquiringAccount.new(
          merchant_id: t.merchant_id,
          terminal_id: t.id,
          acquirer_id: acq.id,
          logid: acq_logid,
        )
      end

      set_unless_missing = lambda{ |attr| r_tacq[attr] || validation_error("tacq for #{acq_logid}: #{attr} is missing") }

      tacq.set(
        tid: set_unless_missing['tid'],
        mid: set_unless_missing['mid'],
        name: set_unless_missing['name'],
        city: set_unless_missing['city'],
        address: set_unless_missing['address'],
        country: set_unless_missing['country'],
        mcc:     set_unless_missing['mcc'],
        postal_code: set_unless_missing['postal_code'],
        status: set_unless_missing['status']
      )

      tacq.save_changes
      tacq.refresh
    end

    def tacq_to_response tacq
      acq = tacq.acquirer
      {
        id: tacq.id,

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

    def resolve_transport_key
      case request['mid']
        when 'NFCWriter'
          InfoSwitch.get_env 'NFC_WRITER_TRANSPORT_KEY', Gateway::Crypto.default_tmk_key_label
        when 'Terminal'
          InfoSwitch.get_env 'TERMINAL_TRANSPORT_KEY', Gateway::Crypto.default_tmk_key_label
        else
          validation_error 'invalid mid'
      end
    end

  end
end
