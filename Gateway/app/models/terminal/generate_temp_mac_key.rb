class Terminal
  class GenerateTempMacKey
    extend ClassFunctional

    def self.call terminal_resolvable, options = {}
      # session keys request
      t = Terminal.resolve(terminal_resolvable) || raise("couldn't find terminal!")

      key_format = options[:key_format] || 'raw'
      session_keys = t.crypto.generate_session_keys key: t.key(:tmk).value, key_format: key_format

      rv = SafeHash.new(
        mac_key_uid: SecureRandom.uuid,
        mac_key:     session_keys['mac_key'],
        mac_key_pos: session_keys['mac_key_pos'],
        mac_key_kcv: session_keys['mac_key_kcv']
      )

      InfoSwitch.log.info({domain: self.to_s}.merge(rv))

      CACHE.write("ApiAuthorization::Authenticator::InfoSwitchHcmacDesSha512Temp/#{t.id}/#{rv[:mac_key_uid]}", rv[:mac_key], expires_in: 1.minute)

      rv
    end
  end
end
