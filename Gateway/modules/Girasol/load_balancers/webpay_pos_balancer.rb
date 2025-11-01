module Girasol
  class WebpayPosBalancer < Gateway::BaseBalancer
    Gateway::Registry.trx_balancers.add('Girasol::WebpayPos' => self)

    # It will simply use the "newest" terminal acquiring account, intended for tests
    def call ctx
      terminal = ctx.terminal
      cc_helper = ctx.cc_helper
      request = ctx.request
      return nil unless terminal

      if ctx.direct_payment?
        return route_direct_payments_via_product ctx, ctx.request[:product]
      end

      credit_debit = request[:custom]['credit_debit']

      cc_entry = cc_helper.resolve_card_type
      ctx.validation_error! "Unknown card BIN for #{cc_helper.masked}" and return nil unless cc_entry

      brand = cc_entry[:brand]
      issuer = cc_entry[:issuer]
      acquirer_logid = nil

      if issuer.to_s.start_with?('cnet-') ||
        brand == 'maestro' ||
        ( brand == 'master' && credit_debit == 'debit' ) ||
        ( brand == 'visa'   && credit_debit == 'debit' )
        acquirer_logid = 'vidanova-pos'

      elsif ( brand == 'master' && credit_debit == 'credit' ) ||
        ( brand == 'visa' && credit_debit == 'credit' ) ||
        ( brand == 'amex' && credit_debit == 'credit' )
        acquirer_logid = 'vidanova-fdms-pos'

      else
        ctx.validation_error! ResponseCode::RC_NO_ASSOCIATED_ACQUIRER, append: "for #{brand} #{credit_debit}" and return nil

      end

      return terminal.get_active_tacq_for_acq_logid_with_link_check(acquirer_logid)
    end

  end
end
