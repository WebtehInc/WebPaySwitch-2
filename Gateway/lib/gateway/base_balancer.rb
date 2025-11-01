module Gateway
  class BaseBalancer
    include Functional


    private

    def parse_product product_s
      product_ary = product_s.to_s.split('/')

      acq_logid = product_ary.shift
      product_logid = product_ary.join('/')
      product_logid = nil if product_logid.blank?

      {
        acq_logid: acq_logid,
        product_logid: product_logid
      }
    end

    def route_direct_payments_via_product ctx, product_s
      return nil unless ctx.direct_payment?

      product = parse_product(product_s)

      ctx.acquirer = Acquirer.find_by_logid(product[:acq_logid])
      ctx.acquirer || ctx.validation_error!(ResponseCode::RC_VALIDATION_ERROR, append: "invalid product: '#{product_s}'")
      ctx.gw       = ctx.acquirer.try(:gateway_factory, ctx)
      ctx.should_have_tacq = ctx.gw&.should_have_tacq?

      if ctx.should_have_tacq
        ctx.terminal.get_active_tacq_for_acq_logid_with_link_check(product[:acq_logid])
      else
        nil
      end
    end

    def installments?(ctx, options = {})
      request = ctx.request
      terminal = ctx.terminal
      return request[:number_of_installments] if request[:number_of_installments]
      acq_logid = options.delete(:acq_logid)
      tacq_logid = options.delete(:tacq_logid)

      tacq = nil
      if acq_logid
        tacq = terminal.get_active_tacq_for_acq_logid_with_link_check(acq_logid) if acq_logid
      elsif tacq_logid
        tacq = terminal.get_active_tacq_for_logid(tacq_logid) if acq_logid
      else
        raise ArgumentError.new('either :tacq_logid or :acq_logid should be present')
      end

      if request[:transaction_type] == 'prepare' && tacq
        rv = ctx.installment_options.call(
          request:   ctx.request,
          tacq:      tacq,
          terminal:  ctx.terminal,
        )
        !rv[:error]
      end
    end

  end
end
