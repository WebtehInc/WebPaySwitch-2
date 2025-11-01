# /api branch
InfoSwitchRodaApp.route("direct-payment/v1.0") do |r|

  json_api = ApiHelper::JsonApiFactory[request, response]

  ApiAuthorization::RouteHelper.call(response, json_api, ApiAuthorization.approved!) do |json|

    r.post "get-payment-status" do
      rv = DirectPaymentApi::V10::GetPaymentStatus[json]
      rv[:response].to_json
    end

  end

  resolver = ApiAuthorization::TerminalResolver
  authorizer = ApiAuthorization::Authorizer[json_api, resolver]

  ApiAuthorization::RouteHelper.call(response, json_api, authorizer) do |json|
    json.merge!(terminal: authorizer[:terminal])

    r.post "start-payment" do
      InfoSwitch.log.debug("Request body: #{request.body.read}")
      rv = DirectPaymentApi::V10::StartPayment[json]
      rv.response.to_json
    end

  end

end

if InfoSwitch.development_system?
  InfoSwitchRodaApp.route("direct-payment/mock-v1.0") do |r|

    r.get "start-payment", Integer do |terminal_id|
      terminal = Terminal[terminal_id]
      req = DirectPaymentApi::V10::StartPayment.mock_object(terminal: terminal).merge(request.params)
      rv = DirectPaymentApi::V10::StartPayment[req]
      resp = rv.response
      response['Content-Type'] = 'application/json'
      {
        request: req,
        response: resp,
      }.
          to_json
    end

    r.get "callback", String, String, String do |acq_logid, uuid, status|
      rv = DirectPaymentApi::V10::DirectPaymentCallbackRunner[acq_logid, {uuid: uuid, status: status}.merge(request.params)]
      ApiHelper::SetHttpResponse[response, rv]
    end

    r.post "callback" do
      rv = DirectPaymentApi::V10::DirectPaymentCallbackRunner['qrcode-sim', request.body]
      ApiHelper::SetHttpResponse[response, rv]
    end

  end
end
