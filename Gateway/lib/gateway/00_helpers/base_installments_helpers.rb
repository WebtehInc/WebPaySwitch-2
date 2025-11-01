module Gateway
  class BaseInstallmentsHelpers < Struct.new(:ctx)
    include ValidationRaisable

    delegate :acquirer, to: :tacq, allow_nil: true

    delegate :logid, to: :acquirer, prefix: true, allow_nil: true
    delegate :issuer_logids, to: :acquirer, allow_nil: true
    delegate :merchant, to: :terminal

    delegate :installments?, :brand, :issuer, to: :cc_helper, prefix: :cc
    alias_method :cc_supports_installments?, :cc_installments?

    def tacq
      ctx[:tacq]
    end

    def request
      ctx[:request]
    end

    def terminal
      ctx[:terminal]
    end

    def cc_helper
      ctx[:cc_helper]
    end

    def validate_amount_and_currency(request, rv)
      if request[:amount].to_i < rv[:min_amount].to_i
        decline_installments("amount should be greater than #{rv[:min_amount].to_f/100}")
      end

      if rv[:max_amount].present?
        if rv[:max_amount].to_i < request[:amount].to_i
          decline_installments("amount should be less than #{rv[:max_amount].to_f/100}")
        end
      end

      if request[:currency].to_i != rv[:currency].to_i
        decline_installments("currency is wrong, should be #{rv[:currency]}")
      end
    end

    def validate_installments_range(request, rv)
      # if no installments range has been given, none shall be validated against
      return unless request[:number_of_installments].present?

      if request[:number_of_installments].to_i < rv[:min_installments].to_i
        decline_installments("number of installments too small, should be greater than #{rv[:min_installments]}")
      end

      if request[:number_of_installments].to_i > rv[:max_installments].to_i
        decline_installments("number of installments too large, should be less than #{rv[:max_installments]}")
      end
    end

    def validate_acquirer_is_issuer
      decline_installments("#{acquirer_logid} can't process #{cc_issuer}") unless acquirer_is_issuer?
    end

    def validate_cc_bin_supports_installments
      decline_installments('BIN not in range') unless cc_supports_installments?
    end

    def transaction_type
      request[:exp_transaction_type] || request[:transaction_type]
    end

    def acquirer_is_issuer?
      acquirer.issuer_logids.include?(cc_issuer)
    end

    def decline_installments reason
      validation_error reason
    end

    def approve_installments min_amount, currency, min_installments, max_installments, options = {}
      {
        min_amount: min_amount,
        min_installments: min_installments,
        max_installments: max_installments,
        currency: currency,
      }.merge(options.compact)
    end

    def validate_grace_period(request, rv)
      return unless request[:grace_period].present?

      unless (rv[:min_grace].to_i..rv[:max_grace].to_i).include? request[:grace_period].to_i
        decline_installments "Grace period doesn't fit into range between: #{rv[:min_grace]} and #{rv[:max_grace]} days"
      end
    end

  end
end
