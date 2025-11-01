# wake up the gateway host if needed (i.e. heroku)
if ENV['GATEWAY_URL']
  Thread.new do
    begin
      Faraday.get(ENV['GATEWAY_URL'])
    rescue Exception
    end
  end
end
