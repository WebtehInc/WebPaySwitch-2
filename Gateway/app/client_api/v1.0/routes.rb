InfoSwitchRodaApp.route("file-api/v1.0/upload") do |r|
  json_api = ApiHelper::JsonApiFactory[request, response, buffered_request: true]
  resolver = ApiAuthorization::TerminalResolver
  authorizer = ApiAuthorization::Authorizer[json_api, resolver]

  ApiAuthorization::RouteHelper.call(response, json_api, authorizer) do |json|
    rv = ClientApi::V10::FileUploader[
      request.env['HTTP_AUTHORIZATION'].to_s,
      request.env['HTTP_IS_OPTIONS'].to_s,
      request.body
    ]
    rv.response.to_json
  end

end

InfoSwitchRodaApp.route("file-api/v1.0/download") do |r|
  json_api = ApiHelper::JsonApiFactory[request, response]
  resolver = ApiAuthorization::TerminalResolver
  authorizer = ApiAuthorization::Authorizer[json_api, resolver]

  ApiAuthorization::RouteHelper.call(response, json_api, authorizer) do |json|
    json.merge!(terminal: authorizer[:terminal]) # let's not do this any more, use resolvables

    ClientApi::V10::FileDownloader[self, json]
  end

end

InfoSwitchRodaApp.route("auth-api/v1.0") do |r|
  json_api = ApiHelper::JsonApiFactory[request, response]

  ApiAuthorization::RouteHelper.call(response, json_api, ApiAuthorization.approved!) do |json|

    # TODO: remove me once https://github.com/MonriPayments/NexgoN5Pos/issues/13 is live
    r.post "generate-tmk" do
      rv = ClientApi::V10::InitializeTmk[json]
      rv.response.to_json
    end

    r.post "initialize-tmk" do
      rv = ClientApi::V10::InitializeTmk[json]
      rv.response.to_json
    end

    r.post "generate-temp-mac-key" do
      rv = ClientApi::V10::GenerateTempMacKey[json]
      rv[:response].to_json
    end
  end

end

# /api branch
InfoSwitchRodaApp.route("api/v1.0") do |r|
  json_api = ApiHelper::JsonApiFactory[request, response]
  resolver = ApiAuthorization::TerminalResolver
  authorizer = ApiAuthorization::Authorizer[json_api, resolver]

  ApiAuthorization::RouteHelper.call(response, json_api, authorizer) do |json|
    json.merge!(terminal: authorizer[:terminal])

    r.post "upload-trx-logs" do
      rv = ClientApi::V10::UploadTrxLogs[json]
      rv.response.to_json
    end

    r.post "configure-terminal" do
      rv = ClientApi::V10::ConfigureTerminal[json]
      rv.response.to_json
    end

    r.post "prepare-transaction" do
      rv = ClientApi::V10::PrepareTransaction[json]
      rv.response.to_json
    end

    r.post "authorize-or-purchase" do
      rv = ClientApi::V10::AuthorizeOrPurchase[json]
      rv.response.to_json
    end

    r.post "adjustment" do
      rv = ClientApi::V10::Adjustment[json]
      rv.response.to_json
    end

    r.post "capture" do
      rv = ClientApi::V10::Capture[json]
      rv.response.to_json
    end

    r.post "refund" do
      rv = ClientApi::V10::Refund[json]
      rv.response.to_json
    end

    r.post "void" do
      rv = ClientApi::V10::Void[json]
      rv.response.to_json
    end

    r.post "technical-reversal" do
      rv = ClientApi::V10::TechnicalReversal[json]
      rv.response.to_json
    end

    r.post "close-day" do
      rv = ClientApi::V10::CloseDay[json]
      rv.response.to_json
    end

  end

end

InfoSwitchRodaApp.route("api/v1.0-mock") do |r|
  response['Content-Type'] = 'application/json'

  r.get("configure-terminal")  { ClientApi::V10::ConfigureTerminal.mock_object.to_json }
  r.get("prepare-transaction") { ClientApi::V10::PrepareTransaction.mock_object.to_json }
  r.get("authorize-or-purchase") { ClientApi::V10::AuthorizeOrPurchase.mock_object.to_json }
  r.get("adjustment/:rrn") { |rrn| ClientApi::V10::Adjustment.mock_object(t: Transaction[rrn.to_i]).to_json }
  r.get("adjustment") { ClientApi::V10::Adjustment.mock_object(t: Transaction.last).to_json }
  r.get("capture/:rrn") { |rrn| ClientApi::V10::Capture.mock_object(t: Transaction[rrn.to_i]).to_json }
  r.get("capture") { ClientApi::V10::Capture.mock_object(t: Transaction.last).to_json }
  r.get("refund/:rrn") { |rrn| ClientApi::V10::Refund.mock_object(t: Transaction[rrn.to_i]).to_json }
  r.get("refund") { ClientApi::V10::Refund.mock_object(t: Transaction.last).to_json }
  r.get("void/:rrn") { |rrn| ClientApi::V10::Void.mock_object(t: Transaction[rrn.to_i]).to_json }
  r.get("void") { ClientApi::V10::Void.mock_object(t: Transaction.last).to_json }
  r.get("technical-reversal/:rrn") { |rrn| ClientApi::V10::TechnicalReversal.mock_object(t: Transaction[rrn.to_i]).to_json } # yes, technical-reversal is matched by systan, but why complicate the mock?
  r.get("technical-reversal") { ClientApi::V10::TechnicalReversal.mock_object(t: Transaction.last).to_json }
  r.get("close-day") { ClientApi::V10::CloseDay.mock_object.to_json }

  r.post("authorization-header") do
    resolver = ApiAuthorization::TerminalResolver
    ApiAuthorization::Authorizer.mock_authorization_header(resolver, Terminal::TEST_AUTHENTICITY_TOKEN, request.env['HTTP_EXP_PATH'], request.body.read)
  end
end
