module Signature
  class AdminHmacSignature
    extend ClassFunctional

    def self.call(request_body, url, options = {})
      uri_path = URI.parse(url).path

      authenticity_token = request_body[:authenticity_token]
      admin_secret = request_body[:secret]
      clear_for_digest = "#{admin_secret}\n#{uri_path}\n#{request_body.to_json}"
      hmac_digest = Digest::SHA512.hexdigest(clear_for_digest)

      infoswitch_hmac_digest_response = ApiAuthorization::Authenticator::InfoSwitchHmacSha512Fixed[{ secret: admin_secret }, "#{uri_path}\n#{request_body.to_json}", hmac_digest]

      return "InfoSwitch-HMAC-SHA512-fixed #{authenticity_token} #{infoswitch_hmac_digest_response[:digest]}"
    end
  end
end
