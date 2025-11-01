redis_conn = proc {
  Redis.new(url: ENV['REDIS_URL'], namespace: "infoswitch/#{::Rails.env}")
}

REDIS = ConnectionPool.new(size: ENV['MAX_REDIS_CONNECTIONS'] || ENV['MAX_THREADS'] || 1, &redis_conn)
