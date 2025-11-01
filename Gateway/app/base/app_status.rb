module InfoSwitch
  class AppStatus
    extend ClassFunctional
    PUMA_THREAD_AVAILABILITY_THRESHOLD = 0.5

    def self.call
      database = future{ rv_or_exception{ DB.select(1).all ? 'OK' : 'NOK' } }
      redis = future{ rv_or_exception{ REDIS.with{ |conn| conn.ping } == 'PONG' ? 'OK' : 'NOK' } }
      hostname = future{ rv_or_exception{ `hostname`.chomp }}
      transaction_archive_queue = future{
        rv_or_exception{
          fetch_transaction_archive_queue
        }
      }
      sidekiq = future do
        ps = Sidekiq::ProcessSet.new
        sidekiq_process_count = ps.count rescue 'unknown'
        sidekiq_master_process_count = ps.find_all{|p| p.tag == "InfoSwitch MASTER"}.count rescue 'unknown'
        min_sidekiq_processes = Integer(ENV['SIDEKIQ_PROCESSES'] || 1)

        rv = nil
        rv ||= rv_or_exception{ sidekiq_process_count.to_i >= min_sidekiq_processes ? nil : "NOK, sidekiq processes: #{sidekiq_process_count}" }
        rv ||= rv_or_exception{ sidekiq_master_process_count.to_i == 1 ? nil : "NOK, master sidekiq processes: #{sidekiq_master_process_count}" }


        rv ||= 'OK'
        rv
      end

      inactive_acquirer_links = future do
        Hash[
          Acquirer.where(manages_link_uptime: true).map do |a|
            active_nodes = a.active_links.map do |node_info|
              node_info[:node]
            end
            inactive_nodes = a.jsecmodule_nodes - active_nodes
            inactive_nodes.any? ? [a.logid, inactive_nodes.join(', ')] : nil
          end.
            compact
        ] rescue {statuses: 'unknown'}
      end

      crypto = future do
        crypto_client = Gateway::Crypto.new
        rv_or_exception{ crypto_client.decrypt(crypto_client.encrypt('OK')) }
      end

      # bring in the futures back

      acquirer_links = inactive_acquirer_links.value.any? ? 'NOK' : 'OK'

      rv = {
        hostname: hostname.value,
        database: database.value,
        redis: redis.value,
        sidekiq: sidekiq.value,
        acquirer_links: acquirer_links,
        crypto: crypto.value,
        inactive_acquirer_links: inactive_acquirer_links.value,
        puma: puma_health_check,
        transaction_archive_queue: transaction_archive_queue.value
      }

      if [:database, :redis, :sidekiq, :acquirer_links, :crypto, :puma].detect{|k| rv[k] != 'OK'}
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
