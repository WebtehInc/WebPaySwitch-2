module GatewayPumaStats
  class GetPumaStats
    extend ClassFunctional
    class FailedHttpResponseError < RuntimeError; end

    def self.call url, body
      authorization_header = Signature::AdminHmacSignature[body, url]
      response = Transporter::FaradayHttp[
        url,
        headers: {"Content-Type": 'application/json', "Accepts": 'application/json', "Authorization": authorization_header},
        body: body.to_json
      ]
      raise FailedHttpResponseError, "Host #{url} returned HTTP code: #{response[:status]}" unless (200...300).include? response[:status].to_i

      response
    end
  end
end
