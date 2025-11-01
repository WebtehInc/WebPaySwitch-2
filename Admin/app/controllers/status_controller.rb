class StatusController < ApplicationController
  def status
    response['Content-Type'] = 'application/json'
    database = ActiveRecord::Base.connection.query('SELECT 1') && "PONG"
    redis = REDIS.with{ |conn| conn.ping }

    render json: {
      database: database,
      redis: redis,
      status: "OK"
    }
  end
end
