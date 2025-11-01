module ApiHelper
  class SetHttpResponse
    extend ClassFunctional

    def self.call response, ctx
      http_code = ctx[:http_code] || 200

      http_body = ctx[:response]
      http_body = http_body.to_json unless http_body.is_a?(String)

      response.status = http_code
      response.write http_body
      response.finish

      ctx[:response]
    end
  end
end
