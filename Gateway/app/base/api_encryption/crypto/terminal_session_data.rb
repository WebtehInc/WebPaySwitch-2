module ApiEncryption::Crypto
  class TerminalSessionData
    include ValidationRaisable

    def self.encrypt json_api, authorizer_rv, clear, options = {}
      terminal = authorizer_rv[:terminal] || validation_error('expected a terminal to have been returned by authorizer')
      data_key = terminal.key(:data)&.value || validation_error('expected the terminal to have a session data key, execute configure-terminal first')
      if clear.is_a?(Roda::RodaPlugins::Streaming::Stream)
        raise "not implemented yet, it's not super simple, so I'm leaving it here"
        # Note: some care needs to be taken here to not overflow the ruby memory, to not ddos the
        # jsecmodule, etc. It would be super-sexy to just return another roda stream - but
        # this research needs to be done another day <3
      end
      terminal.crypto.encrypt(clear, key: data_key)
    rescue Gateway::Crypto::ServerError => e
      validation_error("invalid session keys, #{e.message}")
    end

    def self.decrypt json_api, authorizer_rv, encrypted, options = {}
      terminal = authorizer_rv[:terminal] || validation_error('expected a terminal to have been returned by authorizer')
      data_key = terminal.key(:data)&.value || validation_error('expected the terminal to have a session data key, execute configure-terminal first')
      if encrypted.is_a?(Roda::RodaPlugins::Streaming::Stream)
        raise "not implemented yet, it's not super simple, so I'm leaving it here"
      end
      terminal.crypto.decrypt(encrypted, key: data_key)
    rescue Gateway::Crypto::ServerError => e
      validation_error("invalid session keys, #{e.message}")
    end

  end
end
