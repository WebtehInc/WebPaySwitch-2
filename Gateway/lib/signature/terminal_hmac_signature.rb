module Signature
  class TerminalHmacSignature
    extend ClassFunctional

    def self.call(request_body, url, options = {})
      uri_path = URI.parse(url).path
      if options.slice(:secret, :authenticity_token).count == 2
        secret = options.delete(:secret)
        authenticity_token = options.delete(:authenticity_token)
      else
        secret, authenticity_token = get_secret_and_token_from_terminal request_body
      end

      body_for_header = JSON.parse(request_body).reject { |element| element == 'acq_reference_number' }
      clear_for_digest = "#{secret}\n#{uri_path}\n#{body_for_header.to_json}"
      hmac_digest = Digest::SHA512.hexdigest(clear_for_digest)
      infoswitch_hmac_digest_response = ApiAuthorization::Authenticator::InfoSwitchHmacSha512Fixed[{ secret: secret }, "#{uri_path}\n#{body_for_header.to_json}", hmac_digest]

      return "InfoSwitch-HMAC-SHA512-fixed #{authenticity_token} #{infoswitch_hmac_digest_response[:digest]}"
    end

    def self.get_secret_and_token_from_terminal request_body
      parsed_body = JSON.parse(request_body)
      terminal_authenticity_token = request_body['authenticity_token']
      terminal = Terminal.find_by_authenticity_token(terminal_authenticity_token) || Terminal.where(id: parsed_body['terminal_id']).first

      if terminal.nil?
        parsed_authenticity_token = parsed_body['terminal_authenticity_token'] || parsed_body['authenticity_token']
        terminal = Terminal.find_by_authenticity_token(parsed_authenticity_token)
      end

      [terminal.secret, terminal.authenticity_token]
    end
  end
end
