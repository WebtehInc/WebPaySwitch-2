# database, Redis / Sidekiq stuff
redis_conn = proc {
  Redis.new(url: ENV['REDIS_URL'] || 'redis://localhost:6379', namespace: "infoswitch/#{::Rails.env}") # do anything you want here
}
Sidekiq.configure_client do |config|
  config.redis = ConnectionPool.new(size: ENV['MAX_THREADS'] || 1, &redis_conn)
end
# Sidekiq.configure_server do |config|
#  config.redis = ConnectionPool.new(size: 6, &redis_conn)
# end
