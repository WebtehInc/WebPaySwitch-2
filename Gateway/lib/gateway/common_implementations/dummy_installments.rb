module Gateway::CommonImplementations
  class DummyInstallments < Gateway::BaseInstallments
    Gateway::Registry.installment_options.add('DummyInstallments' => self)

    def build_installment_options ctx
      h = ctx[:helpers]
      return h.decline_installments("unsupported transaction type") unless h.transaction_type == 'purchase'
      return h.decline_installments('BIN not in range') unless h.cc_supports_installments?

      # just call these method, make sure we have all it takes to run them:
      do_development_validations!(ctx) if InfoSwitch.development_system?

      # and continue to approve
      return h.approve_installments(300_00, h.request[:currency], 2, 12, min_grace: 30, max_grace: 60)
    end


    private

    def do_development_validations! ctx
      h = ctx[:helpers]

      h.acquirer_logid == 'xml-sim'
      h.issuer_logids.include?('xml-sim')
      h.cc_supports_installments?
      h.acquirer_is_issuer?
      h.cc_brand == 'wiii'
      h.cc_issuer == 'xml-sim'

      begin
        h.decline_installments('JAO!')
        raise "this statement shouldn't have happened!"
      rescue ValidationRaisable::ValidationError
      end

      h.transaction_type == 'purchase'

      return 'wii :-D'
    end

  end
end
