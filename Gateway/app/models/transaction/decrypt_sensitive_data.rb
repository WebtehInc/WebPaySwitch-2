class Transaction
  class DecryptSensitiveData
    extend ClassFunctional

    def self.call t, options = {}
      crypto = options.delete(:crypto) || Gateway::Crypto.new
      rv = crypto.decrypt Transaction::ENCRYPTED_FIELDS.map{|field| t.send(field)},
        key: t.crypto_spec.to_s
      clear_emv_data = nil
      clear_funding_pan = nil

      if rv[1] && rv[1].to_s != 'null'
        clear_emv_data = JSON.parse(Zlib::Inflate.inflate(rv[1]))
      end

      if rv[2] && rv[2].to_s != 'null'
        clear_funding_pan = rv[2]
      end

      {
        pan: rv[0],
        emv_data: clear_emv_data,
        funding_pan: clear_funding_pan
      }
    end
  end
end
