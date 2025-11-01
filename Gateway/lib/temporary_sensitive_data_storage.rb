class TemporarySensitiveDataStorage
  def self.store key, value, options = {}
    encrypted_value = Gateway::Crypto.new.encrypt(value.to_json)
    CACHE.write(key.to_s, encrypted_value, {expire_in: 15.minutes}.merge(options))
  end

  def self.fetch key, options = {}
    value_from_redis = CACHE.fetch(key.to_s, {expire_in: 15.minutes}.merge(options))
    return nil unless value_from_redis.present?
    rv = JSON.parse(Gateway::Crypto.new.decrypt(value_from_redis))
    rv = rv.with_indifferent_access if rv.is_a?(Hash)
    rv
  end
end
