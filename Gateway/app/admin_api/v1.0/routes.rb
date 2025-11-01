InfoSwitchRodaApp.route("admin/v1.0") do |r|

  json_api = ApiHelper::JsonApiFactory[request, response]
  resolver = ApiAuthorization::DummyResolver[AdminApi::AUTHENTICITY_TOKEN, AdminApi::SECRET]
  authorizer = ApiAuthorization::Authorizer[json_api, resolver]

  ApiAuthorization::RouteHelper.call(response, json_api, authorizer) do |json|
    r.post "get-puma-stats" do
      rv = AdminApi::V10::GetPumaStats.call
      rv.to_json
    end
  end
end
