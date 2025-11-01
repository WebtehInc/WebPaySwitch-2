class PumaStatsController < ApplicationController
  APP_STATUS = "AppStatus/instances"

  def show
    # Get specific puma stats for instance
    @puma_stats = REDIS.with { |redis| redis.get("InfoSwitch/#{Rails.env}/#{APP_STATUS}/#{params[:instance]}") }
    render json: @puma_stats
  end
end
