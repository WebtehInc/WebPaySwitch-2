InfoSwitchRodaApp.route("mifare/v1.0") do |r|

  json_api = ApiHelper::JsonApiFactory[request, response]
  resolver = ApiAuthorization::TerminalResolver
  authorizer = ApiAuthorization::Authorizer[json_api, resolver]

  ApiAuthorization::RouteHelper.call(response, json_api, authorizer) do |json|
    json.merge!(terminal: authorizer[:terminal])

    r.post "session-key-exchange" do
      rv = Mifare::V10::SessionKeyExchange[json]
      rv.to_json
    end

    r.post "generate-master-key" do
      rv = Mifare::V10::GenerateMasterKey[json]
      rv.to_json
    end

  end

end
