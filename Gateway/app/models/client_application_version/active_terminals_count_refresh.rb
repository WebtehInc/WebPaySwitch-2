class ClientApplicationVersion
  class ActiveTerminalsCountRefresh
    include Functional
    include Backgroundable
    sidekiq_options lock: :until_and_while_executing

    def call
      DB[:terminals].where(status: 'active').group_and_count(:application_version).all.each do |result|
        cav = ClientApplicationVersion.where(logid: result[:application_version]).first
        active_terminals_count = result[:count]

        if cav
          cav.update(active_terminals_count: active_terminals_count)
        end
      end
    end
  end
end
