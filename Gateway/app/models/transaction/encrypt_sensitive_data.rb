class Transaction
  class EncryptSensitiveData
    extend ClassFunctional

    def self.call key_spec, attributes
      attributes = attributes.clone
      pan = attributes[:pan]
      emv_data = attributes[:emv_data] || {}
      funding_pan = attributes[:funding_pan]

      crypto = Gateway::Crypto.new

      rv = crypto.encrypt [pan, Zlib::Deflate.deflate(emv_data.to_json, Zlib::BEST_COMPRESSION), funding_pan],
        key: key_spec.to_s
      {
        encrypted_pan: rv[0],
        encrypted_emv_data: rv[1],
        encrypted_funding_pan: rv[2]
      }
    end
  end
end
