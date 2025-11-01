InfoSwitchRodaApp.route("girasol/webpay") do |r|

  json_api = ApiHelper::JsonApiFactory[request, response]
  resolver = ApiAuthorization::DummyResolver.new(Girasol::WEBPAY_AUTHENTICITY_TOKEN, Girasol::WEBPAY_SECRET)
  authorizer = ApiAuthorization::Authorizer[json_api, resolver]

  ApiAuthorization::RouteHelper.call(response, json_api, authorizer) do |json|
    r.post "terminals" do
      rv = Girasol::CreateOrUpdateWebpayTerminal[json]
      rv[:response].to_json
    end

  end

end
