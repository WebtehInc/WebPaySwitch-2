module ApiAuthorization::Authenticator
  class InfoSwitchHcmacDesSha512Temp
    extend ClassFunctional
    include ValidationRaisable

    def self.call resolver_rv, message, req_digest
      result = nil
      terminal = resolver_rv[:terminal] || validation_error("resolver should have returned a terminal object")
      req_digest || validation_error("req_digest is missing")

      begin
        crypto = Gateway::Crypto.new

        _, uuid, hcmac = req_digest.split(/^(.*?):/)
        uuid  || validation_error("uuid missing from digest")
        hcmac || validation_error("hcmac missing from digest")

        mac_key = CACHE.fetch("ApiAuthorization::Authenticator::InfoSwitchHcmacDesSha512Temp/#{terminal.id}/#{uuid}") ||
          validation_error("invalid key uuid, or key expired, did you generate-temp-mac-key recently?")

        hcmac_ok = crypto.hcmac_verify(hcmac, message, key: mac_key)

        if InfoSwitch.development_system?
          InfoSwitch.log.info("HCMAC KCV: " + crypto.get_kcv(mac_key))
        end

      rescue ValidationRaisable::ValidationError, Gateway::Crypto::ArgumentError => e
        result = "#{e.class}: #{e.message}"
        binding.pry if $pry and !InfoSwitch.travis?

      rescue Gateway::Crypto::ServerError => e
        # hcmac is not good
      end

      if InfoSwitch.development_system?
        temp_mac_key = terminal.generate_temp_mac_key
        calculated_digest = "#{temp_mac_key[:mac_key_uid]}:#{crypto.hcmac_generate(message, key: temp_mac_key[:mac_key])}"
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
