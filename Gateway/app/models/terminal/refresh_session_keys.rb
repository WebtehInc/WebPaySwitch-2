class Terminal
  class RefreshSessionKeys
    extend ClassFunctional
    include ValidationRaisable

    def self.call terminal_resolvable, options = {}
      # session keys request
      t = Terminal.resolve(terminal_resolvable) || raise("couldn't find terminal!")

      key_format = options[:key_format] || 'raw'
      t.key(:tmk) || validation_error('tmk not defined on terminal')
      session_keys = Gateway::Crypto.new.generate_session_keys key: t.key(:tmk).value, key_format: key_format

      DB.transaction do
        t.set_key(:pin,  value: session_keys['pin_key'],  kcv: session_keys['pin_key_kcv'])
        t.set_key(:data, value: session_keys['data_key'], kcv: session_keys['data_key_kcv'])
        t.set_key(:mac,  value: session_keys['mac_key'],  kcv: session_keys['mac_key_kcv'])
      end

      rv = {
        pin_key: t.key(:pin),
        data_key: t.key(:data),
        mac_key: t.key(:mac),
        pin_key_pos: session_keys['pin_key_pos'],
        data_key_pos: session_keys['data_key_pos'],
        mac_key_pos: session_keys['mac_key_pos'],
      }

      rv
    end
  end
end
