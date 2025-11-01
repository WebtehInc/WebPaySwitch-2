# TODO: doesn't work, a beer of gold for who figures out why it works correctly on 70% of the time

# require 'sequel/plugins/serialization'
# require './lib/sequel_extension/compressed_hash'
#
# Sequel::Plugins::Serialization.register_format(:compressed_hash,
#   SequelExtension::CompressedHash.method(:serialize),
#   SequelExtension::CompressedHash.method(:deserialize),
# )
