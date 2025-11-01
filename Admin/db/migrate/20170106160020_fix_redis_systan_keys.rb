class FixRedisSystanKeys < ActiveRecord::Migration
  def up
    REDIS.with do |redis|
      Acquirer.where(manages_link_uptime: true).map do |a|
        new_value = redis.get("counters/null").to_i+10000
        puts "Set systan of #{a.logid} to #{new_value}"
        redis.set("systans/#{a.jsecmodule_logid}", new_value)
      end
    end
  end

  def down
  end
end
