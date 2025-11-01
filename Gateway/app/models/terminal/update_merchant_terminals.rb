class Terminal
  class UpdateMerchantTerminals
    include Functional
    include ValidationRaisable

    SAFE_ATTRIBUTES = ['load_balancer', 'installment_options'].sort

    def call merchant_name, arg_attributes
      attrs = Hash::EnforceSafeKeys[SAFE_ATTRIBUTES, arg_attributes]
      validation_error("No attrs to be changed") if attrs.empty?

      m = Merchant.where(name: merchant_name).first ||
        validation_error("Merchant with name '#{merchant_name}' could not be found")

      SingleFileLogger.call(:UpdateMerchantTerminals) do |log|
        log["Updating #{merchant_name} POSes"]
        Sequel::MassUpdater.call(Terminal.where(merchant_id: m.id), attrs) do |terminal, changes|
          log["  #{terminal.id},#{changes.flatten.join(',')}"]
        end
        log["Committed!"]
      end
    end

  end
end
