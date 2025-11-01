module ApiEncryption
  class Encoder
    extend ClassFunctional

    def self.call json_api, authorizer_rv, message
      raw_response = message
      return raw_response unless json_api[:http_encryption]

      crypto = CryptoResolver[json_api[:http_encryption]]
      crypto.encrypt(json_api, authorizer_rv, raw_response)
    end
  end
end
