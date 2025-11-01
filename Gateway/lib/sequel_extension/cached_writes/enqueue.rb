module SequelExtension::CachedWrites
  class Enqueue
    extend ClassFunctional

    def self.call ns, model_attrs, options = {}
      storage_hash = {
        a: model_attrs,
        o: options
      }
      storage_hash.delete_blanks

      REDIS.with do |redis|
        redis.lpush  CacheKey["CachedWrites/#{ns}"], ActiveSupport::Gzip.compress(storage_hash.to_json)
        redis.expire CacheKey["CachedWrites/#{ns}"], 1.week
      end

      true
    end
  end
end
