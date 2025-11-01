InfoSwitchRodaApp.route("monitor") do |r|

  r.basic_auth { |user, pass| [user, pass] == ['monitor', InfoSwitchRodaApp::MONITOR_USER_PASSWORD] }

  r.get "status" do
    response['Content-Type'] = 'application/json'
    rv = InfoSwitch::AppStatus.call
    rv.to_json
  end

  r.get "node-status" do
    response['Content-Type'] = 'application/json'
    rv = InfoSwitch::NodeStatus.call
    rv.to_json
  end
end
