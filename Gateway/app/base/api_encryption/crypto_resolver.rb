module ApiEncryption
  class CryptoResolver
    extend ClassFunctional
    include ValidationRaisable

    def self.call http_encryption
      if http_encryption == 'InfoSwitch-Terminal-SessionData'
        Crypto::TerminalSessionData
      elsif http_encryption == 'InfoSwitch-Terminal-SessionData;zlib'
        Crypto::TerminalSessionDataZlib
      else
        validation_error("HTTP header Encryption is invalid: #{http_encryption}")
      end
    end

  end
end
