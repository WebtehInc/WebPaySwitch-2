class Event
  class Compacter
    include Sidekiq::Worker
    sidekiq_options lock: :until_and_while_executing

    def perform
      PeriodicCronTask.call :event_compacting, every: 1.hour do |task|
        Event.log_and_go(:kind => 'event_compacting') do
          last_compacted_time = to_time(task[:last_compacted_time]) || (Time.now - 5.hours)
          last_compacted_time = last_compacted_time.at_beginning_of_hour
          end_compacting_time = last_compacted_time + 1.hour

          rv = {}
          rv[:time_now] = Time.now
          rv[:segments] = []

          while end_compacting_time <= Time.now.at_beginning_of_hour - 1.hour
            compacted = Event.
              where(created_at: last_compacted_time..end_compacting_time).
              where(counter: 1).
              compact_events!

            seg = {}
            seg[:from] = last_compacted_time.to_s
            seg[:to] = end_compacting_time.to_s
            seg[:changes] = compacted
            rv[:segments] << seg

            last_compacted_time = end_compacting_time
            end_compacting_time = last_compacted_time + 1.hour
          end

          InfoSwitch.log.info rv

          task[:last_compacted_time] = last_compacted_time
        end
      end
    end

    def to_time time
      if time == nil
        nil
      elsif time.is_a?(String)
        Time.parse(time)
      else # is a date/time
        time
      end
    end

  end
end
