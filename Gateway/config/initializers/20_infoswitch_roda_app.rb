class InfoSwitchRodaApp < Roda

  plugin :multi_route
  plugin :basic_auth

  MONITOR_USER_PASSWORD = InfoSwitch.get_env('MONITOR_USER_PASSWORD', 'monitor')

  route do |r|
    # GET / request
    r.root do
      r.redirect 'https://github.com/info-sig'
    end

    r.multi_route
  end

end
