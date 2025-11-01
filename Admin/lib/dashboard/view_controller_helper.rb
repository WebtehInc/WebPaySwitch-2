module Dashboard
  class ViewControllerHelper
    include Functional

    APP_STATUS = "AppStatus/instances"

    def call
      body = { secret: SECRET, authenticity_token: AUTHENTICITY_TOKEN }
      url = begin
        gateway_url = InfoSwitch.get_env('GATEWAY_URL', 'http://localhost:8080')
        "#{gateway_url}/admin/v1.0/get-puma-stats"
      end

      begin
        get_puma_stats = GatewayPumaStats::GetPumaStats[url, body]
        puma_stats = JSON.parse(get_puma_stats[:body])
        puma_worker_stats = puma_stats['worker_status']&.map{|w| w.merge(w['last_status']).except('last_status')}
      rescue Exception => e
        Event.exception(e)
        puma_stats = {}
        puma_worker_stats = []
      end

      gateway_instance_stats = []
      gateway_instances = REDIS.with { |redis| redis.sscan(CacheKey["InfoSwitch/#{Rails.env}/AppStatus/instances"], 0) }.dig(1)
      gateway_instances.each do |gw_instance|
        gw_instance_details = REDIS.with { |redis| redis.get(CacheKey["InfoSwitch/#{InfoSwitch.env}/AppStatus/instances/#{gw_instance}"]) } || {}.to_json

        parsed_gw_instance_details = JSON.parse(gw_instance_details)
        if parsed_gw_instance_details.present?
          # Apparently the 0 in the que breaks here
          gateway_status = parsed_gw_instance_details["app_status"]["status"]
          gateway_status_errors = parsed_gw_instance_details["app_status"].select { |k, v| (k != 'status' && v.to_s.include?("NOK")) }
        else
          gateway_status = "NOK"
          gateway_status_errors = {}
        end

        gateway_instance_stats << [gw_instance, gateway_status, gateway_status_errors]
      end
      {
        puma_stats: puma_stats,
        puma_worker_stats: puma_worker_stats,
        gateway_instances: gateway_instance_stats,
        sidekiq_stats: Sidekiq::Stats.new
      }
    end
  end
end
