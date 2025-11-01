module TransactionExport
  module GpgWrapper

    def self.wrap_invalid_value_in_tests key_spec
      yield
    rescue GPGME::Error::InvalidValue => e
      if InfoSwitch.env?(:test)
        warn "Probably an old PGP key, failed to encrypt file: #{key_spec.key_id}, check GNUPGHOME"
        return nil
      end
      raise e
    end

    def self.encrypt_file key_spec, path_to_clear, path_to_encrypted
      path_to_key = key_spec.path
      key_id = key_spec.key_id
      GPGME::Key.import(File.open(path_to_key)) # only needed if the key has not been imported previously

      rv = nil
      crypto = GPGME::Crypto.new :always_trust => true, armored: true
      File.open(path_to_clear) do |in_file|
        File.open(path_to_encrypted, 'wb') do |out_file|
          wrap_invalid_value_in_tests(key_spec) do
            rv = crypto.encrypt in_file, :output => out_file, :recipients => key_id
          end
        end
      end

      # D "Encryption complete for #{key_id}"

      rv
    end

    def self.decrypt_file key_spec, path_to_encrypted, path_to_clear
      path_to_key = key_spec.path # not used, good
      key_id = key_spec.key_id
      path_to_secret_key = key_spec.secret_path
      password = key_spec.password

      GPGME::Key.import(File.open(path_to_secret_key)) # only needed if the key has not been imported previously

      rv = nil
      crypto = GPGME::Crypto.new :always_trust => true, armored: true
      File.open(path_to_encrypted) do |in_file|
        File.open(path_to_clear, 'wb') do |out_file|
          wrap_invalid_value_in_tests(key_spec) do
            options = {:output => out_file, :recipients => key_id, :password => password, passphrase: password}
            if GPGME::Engine.info[0].version =~ /^2/
              options[:pinentry_mode] = GPGME::PINENTRY_MODE_LOOPBACK
            end
            rv = crypto.decrypt in_file, options
          end
        end
      end

      # D "Decryption complete for #{key_id} (development mode)"

      rv
    end

  end
end
