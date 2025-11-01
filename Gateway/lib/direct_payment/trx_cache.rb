module DirectPayment
  class TrxCache
    def self.fetch uuid
      raw_payload = CACHE.fetch(CacheKey["DirectPayment::TrxCache/#{uuid}"])
      return nil unless raw_payload
      JSON.parse(raw_payload)['id']
    end

    def self.store trx, options = {}
      payload = {id: trx.id}.to_json
      uuid = options[:uuid] || TestableSecureRandom.uuid
      CACHE.write(CacheKey["DirectPayment::TrxCache/#{uuid}"], payload, expires_in: 5.minutes)
      uuid
    end
  end
end
