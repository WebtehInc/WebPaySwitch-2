module TransactionExport
  class KeySpec < Struct.new(:path, :key_id, :secret_path, :password)
    def self.from_env key, default
      args = InfoSwitch.get_env(key, default, warn: true)&.split(':')
      return nil unless args

      path = args.shift
      key_id = args.shift
      secret_path = args.shift
      password = args.join(':')

      InfoSwitch.log.warn "#{path} does not lead to a file" unless File.exists? path
      InfoSwitch.log.warn "#{secret_path} does not lead to a file" if secret_path and !File.exists?(secret_path)

      new(path, key_id, secret_path, password)
    end
  end
end
