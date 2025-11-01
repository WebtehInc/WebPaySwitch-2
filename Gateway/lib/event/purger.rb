class Event
  class Purger
    include Sidekiq::Worker
    sidekiq_options lock: :until_and_while_executing

    def perform
      InfoSwitch.log.info "Event::Purger purge complete, result: #{Event.purge_old.to_yaml}"
    end

  end
end
