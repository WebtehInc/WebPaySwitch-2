InfoSwitchRodaApp.route("merchant/v1.0") do |r|

  json_api = ApiHelper::JsonApiFactory[request, response]
  resolver = ApiAuthorization::MerchantResolver
  authorizer = ApiAuthorization::Authorizer[json_api, resolver]

  ApiAuthorization::RouteHelper.call(response, json_api, authorizer) do |json|
    json.merge!(merchant: authorizer[:merchant]) # let's not do this any more
    r.post "create-or-update-terminal" do
      rv = MerchantApi::V10::CreateOrUpdateTerminal[json]
      rv[:response].to_json
    end

    r.post "show-terminal" do
      rv = MerchantApi::V10::ShowTerminal[json]
      rv[:response].to_json
    end

    r.post "authorize-or-purchase" do
      rv = ClientApi::V10::AuthorizeOrPurchase[json, merchant_route: true]
      rv.response.to_json
    end

    r.post "capture" do
      rv = ClientApi::V10::Capture[json, merchant_route: true]
      rv.response.to_json
    end

    r.post "refund" do
      rv = ClientApi::V10::Refund[json, merchant_route: true]
      rv.response.to_json
    end

    r.post "void" do
      rv = ClientApi::V10::Void[json, merchant_route: true]
      rv.response.to_json
    end
  end
end
