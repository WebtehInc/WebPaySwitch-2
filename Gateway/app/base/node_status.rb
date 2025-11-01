module InfoSwitch
  class NodeStatus
    extend ClassFunctional
    PUMA_THREAD_AVAILABILITY_THRESHOLD = 0.1

    def self.call
      database = future{ rv_or_exception{ DB.select(1).all ? 'OK' : 'NOK' } }
      redis = future{ rv_or_exception{ REDIS.with{ |conn| conn.ping } == 'PONG' ? 'OK' : 'NOK' } }
      hostname = future{ rv_or_exception{ `hostname`.chomp }}

      crypto = future do
        crypto_client = Gateway::Crypto.new
        rv_or_exception{ crypto_client.decrypt(crypto_client.encrypt('OK')) }
      end

      # bring in the futures back

      rv = {
        hostname: hostname.value,
        database: database.value,
        redis: redis.value,
        crypto: crypto.value,
        puma: puma_health_check,
      }

      if [:database, :redis, :crypto, :puma].detect{|k| rv[k] != 'OK'}
        rv.merge!(status: 'NOK')
      else
        rv.merge!(status: 'OK')
      end

      rv
    end

    def self.fetch_transaction_archive_queue
      REDIS.with { |conn| conn.llen(CacheKey["CachedWrites/Transaction::Record"]) }
    end

    def self.puma_health_check
      rv = 'OK'

      stats = Yabeda::Puma::Plugin::Statistics::Fetcher.call.with_indifferent_access
      return "NOK" unless stats[:worker_status][0]['last_status']['max_threads']

      workers = stats['worker_status'].map{|w| w.merge(w['last_status']).except('last_status')}
      total_threads = workers.map{|w| w['max_threads']}.sum
      free_threads  = workers.map{|w| w['pool_capacity']}.sum

      if free_threads < total_threads * PUMA_THREAD_AVAILABILITY_THRESHOLD
        rv = "NOK: #{free_threads} < #{total_threads * PUMA_THREAD_AVAILABILITY_THRESHOLD}"
      end

      rv
    end

    private

    def self.future
      Concurrent::Future.execute{ yield }
    end

    def self.rv_or_exception
      yield
    rescue Exception => e
      InfoSwitch.log.error e
      "#{e.class}: #{e.message}"
    end

  end
end
