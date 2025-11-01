module ApiAuthorization::Authenticator
  class InfoSwitchHcmacDesSha512
    extend ClassFunctional
    include ValidationRaisable

    def self.call resolver_rv, message, req_digest
      result = nil
      terminal = resolver_rv[:terminal] || validation_error("resolver should have returned a terminal object")
      mac_key = terminal.key(:mac).try(:value) ||
        validation_error("execute configure-terminal first")

      begin
        crypto = Gateway::Crypto.new
        hcmac_ok = crypto.hcmac_verify(req_digest, message, key: mac_key)

      rescue ValidationRaisable::ValidationError, Gateway::Crypto::ArgumentError => e
        result = "#{e.class}: #{e.message}"

      rescue Gateway::Crypto::ServerError => e
        # hcmac is not good
      end

      if InfoSwitch.development_system?
        calculated_digest = crypto.hcmac_generate(message, key: mac_key)
      end

      result ||= 'Digest is wrong' unless hcmac_ok

      result ||= 'approved'

      {
        clear: message,
        digest: calculated_digest,
        result: result
      }
    end


  end
end
