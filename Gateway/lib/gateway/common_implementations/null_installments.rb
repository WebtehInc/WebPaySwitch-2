module Gateway::CommonImplementations
  class NullInstallments < Gateway::BaseInstallments
    Gateway::Registry.installment_options.add('NullInstallments' => self)

    def build_installment_options ctx
      h = ctx[:helpers]
      return h.decline_installments("unsupported on this terminal")
    end

  end
end
