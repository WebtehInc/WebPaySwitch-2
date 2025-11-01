# TODO: doesn't work, a beer of gold for who figures out why it works correctly on 70% of the time

module SequelExtension
  module CompressedHash

    def serialize(value)
      # puts "serialize #{value.class} #{value.to_s}"
      rv = value_to_binary(value.to_json)
      # puts "   rv = #{rv.class} #{rv.inspect}"
      rv
    end

    def deserialize(value)
      # puts "deserialize #{value.class} #{value.to_s}"
      rv = case value
             when NilClass
               {}
             when Sequel::SQL::Blob
               value_to_hash(value.to_s)
             else
               value_to_hash(PG::Connection.unescape_bytea(value))
           end
      # puts "   rv = #{rv.class} #{rv.inspect}"
      rv
    end

    private

    def value_to_hash(value)
      JSON.parse(
        ActiveSupport::Gzip.decompress(value)
      )&.with_indifferent_access ||
        {}.with_indifferent_access
    end

    def value_to_binary(value)
      PG::Connection.escape_bytea(ActiveSupport::Gzip.compress(value))
    end

    extend self
  end
end
