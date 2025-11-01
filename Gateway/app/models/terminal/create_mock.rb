class Terminal
  class CreateMock
    extend ClassFunctional

    # Note: you can get new tmk_value & tmk_kcv by executing
    #   Gateway::Crypto.new.generate_session_keys
    # and taking one of the key pairs

    def self.call options = {}
      merchant_name = options.delete(:merchant_name) || 'Development'
      m = Merchant.where(name: merchant_name).last || Merchant.create(name: merchant_name)
      location_indicator = options.delete(:location) || 'merchant'

      ClientApplicationVersion.create_mock(options.delete(:cav) || {})

      terminal_parameters = { wii: true }

      # acq options are a subnode in the TerminalAcquiringAccount's create_mock, meh
      no_tacqs = options.delete(:no_tacqs)
      acq_options = options.delete(:acq) || {}
      tacq_options = options.delete(:tacq) || {}
      tacq_options.merge!(acq: acq_options)

      fixed_keys = options.delete(:fixed_keys)
      multiacquiring = options.delete(:multiacquiring)

      if options[:tmk]
        tmk = {
          our: options.delete(:tmk),
          kcv: options.delete(:tmk_kcv)
        }
        tmk[:their] = options.delete(:tmk_their) || tmk[:our]&.split(':')&.last || raise("tmk :their can't be resolved")

      elsif options[:location_indicator] == 'e-commerce'
        tmk = {}

      elsif !fixed_keys
        # NOTE TO FUTURE SELF on THIS $tmk
        #   This bastard caching move by assigning a global to reduce the number of configure-terminal
        #   calls cost me 5-6 hours of crazy fucking bug-hunting because terminal_parameters['pos_tmk']
        #   wasn't in sync with the rest.
        #
        #   The symptoms were:
        #     1. that MockCrypto#encode_pin saw a different PIN key than what was in TerminalKey
        #     2. that terminal_parameters['pos_tmk'] didn't match it's KCV with terminal.key(:kcv)
        #
        crypto = Gateway::Crypto.new
        tmk = $tmk ||= crypto.generate_keys_for_export(our_key: 'tmk_test', their_key: 'tmk_test')

      else
        tmk = {
          our: InfoSwitch.crypto_profile[:fixed_tmk],
          their: InfoSwitch.crypto_profile[:fixed_their_tmk],
          kcv: '388603'
        }

      end

      terminal_parameters.merge!(pos_tmk: tmk[:their]) if tmk[:their]

      t = Terminal.create({
        merchant_id: m.id,
        authenticity_token: TEST_AUTHENTICITY_TOKEN,
        secret: TEST_TERMINAL_SECRET,
        name: 'Dev Terminal',
        application_version: '1.0 Blue Penguin',

        load_balancer: 'DummyBalancer',
        installment_options: 'DummyInstallments',
        location_indicator: location_indicator,

        terminal_parameters: terminal_parameters,

        default_acquirer_logid: 'xml-sim',

        status: 'active'
      }.merge(options))

      t.set_key(:tmk,
        value: tmk[:our],
        kcv:   tmk[:kcv]
      )

      unless no_tacqs
        TerminalAcquiringAccount.create_mock t, tacq_options
        if acq_options[:logid]
          t.update(default_acquirer_logid: acq_options[:logid])
        end
      end

      if multiacquiring
        TerminalAcquiringAccount.create_mock(
          t,
          logid: 'xml-sim2-tacq',
          tid: 'tid2', mid: 'mid2',
          acq: {gateway: 'GwXmlSim2', dcc_provider: 'GwXmlSim2', logid: 'xml-sim2', name: "XML Simulator 2"}
        )
        TerminalAcquiringAccount.create_mock(
          t,
          logid: 'xml-sim3-tacq',
          tid: 'tid3', mid: 'mid3', status: 'inactive',
          acq: {gateway: 'GwXmlSim2', dcc_provider: 'GwXmlSim2', logid: 'xml-sim2', name: "XML Simulator 2"}
        )
      end

      t.reload
      t
    end
  end
end
