module Gateway::CommonImplementations
  class DummyBalancer < Gateway::BaseBalancer
    Gateway::Registry.trx_balancers.add('DummyBalancer' => self)

    # It will simply use the tacq under default_acquirer_logid
    def call ctx
      terminal = ctx.terminal
      return nil unless terminal

      if InfoSwitch.development_system? && ['capture', 'refund', 'void', 'technical_reversal', 'auto_reversal'].include?(ctx.transaction_type)
        raise "I should not have been called for a #{ctx.transaction_type}"
      end

      if ctx.direct_payment?
        return route_direct_payments_via_product ctx, ctx.request[:product]
      end

      terminal.get_active_tacq_for_acq_logid_with_link_check(terminal.default_acquirer_logid)
    end

  end
end
