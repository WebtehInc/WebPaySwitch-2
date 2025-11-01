module Gateway
  module Registry
    def gateways
      @gateways ||= ModuleRegistry.new(ancestor: BaseGateway)
    end

    def installment_options
      @installment_options ||= ModuleRegistry.new(ancestor: BaseInstallments)
    end

    def trx_balancers
      @trx_balancers ||= ModuleRegistry.new(ancestor: BaseBalancer)
    end

    def dcc_providers
      @dcc_providers ||= ModuleRegistry.new(ancestor: BaseGateway)
    end

    extend self
  end
end
