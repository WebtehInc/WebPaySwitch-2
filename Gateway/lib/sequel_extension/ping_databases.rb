module SequelExtension
  class PingDatabases
    include Functional
    include Backgroundable

    def call
      futures = []

      futures << run_ping("InfoSwitch Redis"){REDIS.with{ |redis| redis.ping }}
      futures << run_ping("InfoSwitch Main PG"){Transaction.ping}

      Hash[
        futures.map{|k, f| [k, f.value || f.exception]}
      ]
    end


    private

    def run_ping(service)
      [
        service,
        Concurrent::Future.execute{yield}
      ]
    rescue Exception => e
      warn "WARN PingDatabases #{service}: #{e.class} #{e.message}"
    end
  end
end
