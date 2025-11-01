module Gateway::CommonImplementations
  module DictatedByClient

    class Installments < Gateway::BaseInstallments
      Gateway::Registry.installment_options.add('DictatedByClient' => self)

      def build_installment_options ctx
        request = ctx[:request]
        h = ctx[:helpers]
        return nil unless ctx[:terminal]

        installment_logids = request.dig(:custom, 'tacq_installments_logids')
        unless installment_logids.is_a?(Array)
          return h.decline_installments("custom/tacq_installments_logids must be an array")
        end

        if installment_logids.include?(h.tacq.logid)
          return h.approve_installments(0_00, request[:currency], 1, 999999)
        else
          return h.decline_installments("client disabled installments for this tacq: #{h.tacq.logid}")
        end
      end
    end

    class Balancer < Gateway::BaseBalancer
      Gateway::Registry.trx_balancers.add('DictatedByClient' => self)

      def call ctx
        terminal = ctx.terminal
        request = ctx.request
        return nil unless terminal

        if ctx.direct_payment?
          return route_direct_payments_via_product ctx, ctx.request[:product]
        end

        logids = request.dig(:custom, 'tacq_logids')
        unless logids.is_a?(Array)
          ctx.validation_error! ResponseCode::RC_VALIDATION_ERROR, append: "custom/tacq_logids must be an array"
          return nil
        end

        logids.each do |logid|
          rv = terminal.get_active_tacq_for_logid(logid)
          return rv if rv
        end

        nil
      end
    end

  end
end
