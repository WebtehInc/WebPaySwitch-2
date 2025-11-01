module ApiEncryption
  class Decoder
    extend ClassFunctional

    def self.call json_api, authorizer_rv
      raw_request = json_api[:raw]
      return raw_request unless json_api[:http_encryption]

      crypto = CryptoResolver[json_api[:http_encryption]]
      crypto.decrypt(json_api, authorizer_rv, raw_request)
    end
  end
end
