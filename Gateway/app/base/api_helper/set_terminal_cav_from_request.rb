module ApiHelper
  class SetTerminalCavFromRequest
    extend ClassFunctional
    include ValidationRaisable

    def self.call ctx, options = {}
      terminal = ctx[:terminal]
      request  = ctx[:request]
      locally_originated = options.delete(:locally_originated)
      merchant_route = ctx[:merchant_route]
      return unless terminal

      cav_from_request = ClientApplicationVersion.resolve(request[:application_version])
      msg_prefix = "application_version #{request[:application_version]}"

      if locally_originated || merchant_route
        return terminal.client_application_version
      end

      unless cav_from_request
        validation_error("#{msg_prefix} is not supported")
        return
      end

      # update cav if changed
      if terminal.application_version.to_s != request[:application_version]
        terminal.client_application_version = cav_from_request
        terminal.update(application_version: request[:application_version])
        ClientApplicationVersion::ActiveTerminalsCountRefresh.perform_in(5.minutes)
      end

      # and then do the validations - so we know what happened
      if !cav_from_request.live?
        validation_error("#{msg_prefix} is out-dated/inactive, needs immediate upgrade")
      end

      cav_from_request
    end

  end
end
