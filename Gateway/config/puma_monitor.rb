class PumaMonitor
  APP_STATUS_INSTANCES = "InfoSwitch/#{RACK_ENV}/AppStatus/instances"

  def self.call
    app_status = InfoSwitch::AppStatus.call
    store_gw_instance_details_to_redis app_status
    app_status.to_json
  end

  def self.run_thread!
    Thread.new do
      loop { call; sleep 5 }
    end
  end

  def self.get_gw_instance_name
    Socket.gethostname
  end

  def self.store_gw_instance_details_to_redis app_status
    gw_details = {
      hostname: get_gw_instance_name,
      updated_at: Time.now.utc,
      app_status: app_status,
      puma_stats: Yabeda::Puma::Plugin::Statistics::Fetcher.call,
      redis: {
        connection: REDIS.with{|redis| redis.connection},
        role: REDIS.with{|redis| redis.role},
        info: REDIS.with{|redis| redis.info},
      }
    }
    CACHE.write("AppStatus/instances/#{get_gw_instance_name}", gw_details.to_json, expire_in: 2.days)
    update_instance_list(get_gw_instance_name)
  end

  def self.update_instance_list hostname
    instance_list = REDIS.with do |redis|
      redis.sadd?(CacheKey[APP_STATUS_INSTANCES], hostname)
      redis.sscan(CacheKey[APP_STATUS_INSTANCES], 0)
    end.
      dig(1)

    if instance_list.present?
      instance_list.each do |instance_name|
        instance_details = CACHE.fetch("AppStatus/instances/#{instance_name}")
        REDIS.with do |redis|
          redis.srem? CacheKey[APP_STATUS_INSTANCES], instance_name unless instance_details
        end
      end
    end
  end
end
