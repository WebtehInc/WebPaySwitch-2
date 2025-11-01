module Gateway
  class BaseInstallments
    include Functional
    include ValidationRaisable


    def call(ctx)
      request = ctx[:request] || throw('request missing')
      tacq = ctx[:tacq]
      ctx[:terminal] ||= tacq.try(:terminal)
      terminal = ctx[:terminal]
      ctx[:cc_helper] = CreditCard.new(request[:pan])
      h = ctx[:helpers] = Gateway::BaseInstallmentsHelpers.new(ctx)

      unless terminal && request[:amount] && request[:currency] && h.cc_helper && h.transaction_type
        h.decline_installments('missing attributes')
      end
      unless h.acquirer
        h.decline_installments('acquirer unavailable')
      end

      rv = build_installment_options(ctx)
      return rv if rv[:error].present?

      h.validate_amount_and_currency(request, rv)
      h.validate_installments_range(request, rv)
      h.validate_grace_period(request, rv)

      return rv
    rescue ValidationRaisable::ValidationError => e
      reason = e.message
      return({
        error: ResponseCode::RC_UNSUPPORTED_INSTALLMENTS.with(append: reason)
      })
    end

    def build_installment_options(ctx)
      throw "Implement me in child class"
    end

  end
end
