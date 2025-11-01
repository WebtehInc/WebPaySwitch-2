module Gateway

  class Crypto

    include Gateway::Helpers::IsoUtil

    class Error < StandardError; end
    class ArgumentError < Error; end

    class ServerError < Error
      def invalid_session_keys?
        message =~ /PIN Block Error/ || message =~/PIN format error/ || message =~/BadPaddingException/
      end
    end

    ZERO_BLOCK = "0000000000000000"
    AES_ZERO_BLOCK = "00000000000000000000000000000000"
    SUPPORTED_PIN_BLOCK_FORMATS = ['ISO0', 'ISO1']

    attr_writer :default_data_crypto_spec, :default_tmk_key_label, :host, :default_crypto_interface

    def encrypt clear, options = {}
      options = options.clone
      crypto_spec = Gateway::CryptoSpec[options.delete(:key) || default_data_crypto_spec.key_label]
      mode = options.delete(:mode) || crypto_spec.mode || 'data'
      iv = options.delete(:iv)

      request = {
        action: "encrypt",
        interface: crypto_spec.interface,
        key: crypto_spec.to_jsecmodule_key,
        mode: mode
      }
      request.merge!(iv: iv) if iv
      if mode == 'data'
        clear.is_a?(Array) ? request.merge!(clear_array: clear.map{|x| to_base64(x)}) : request.merge!(clear: to_base64(clear))
      else
        clear.is_a?(Array) ? request.merge!(clear_array: clear) : request.merge!(clear: clear)
      end
      response = api_call request

      clear.is_a?(Array) ? response["encrypted_array"] : response["encrypted"]
    end

    def decrypt encrypted, options = {}
      options = options.clone
      crypto_spec = Gateway::CryptoSpec[options.delete(:key) || default_data_crypto_spec.key_label]
      mode = options.delete(:mode) || crypto_spec.mode || 'data'
      iv = options.delete(:iv) || crypto_spec.iv

      request = {
        action: "decrypt",
        interface: crypto_spec.interface,
        key: crypto_spec.to_jsecmodule_key,
        mode: mode
      }
      request.merge!(iv: iv) if iv
      encrypted.is_a?(Array) ? request.merge!(encrypted_array: encrypted) : request.merge!(encrypted: encrypted)
      response = api_call request

      if mode == 'data'
        encrypted.is_a?(Array) ? response["clear_array"].map{|x| from_base64(x)} : from_base64(response["clear"])
      else
        encrypted.is_a?(Array) ? response["clear_array"] : response["clear"]
      end
    end

    def hex_get_kcv key
      get_kcv(key_hex_to_base64(key)).upcase
    end

    def hex_encrypt_key clear, options = {}
      options = {mode: 'key-exchange'}.merge(options).merge(key: key_base64_to_hex(options[:key]))
      clear_b64 = key_hex_to_base64(clear)
      base64_to_hex(encrypt(clear_b64, options)).upcase
    end

    def hex_decrypt_key encrypted, options = {}
      options = {mode: 'key-exchange'}.merge(options).merge(key: key_base64_to_hex(options[:key]))
      clear_b64 = key_hex_to_base64(encrypted)
      base64_to_hex(decrypt(clear_b64, options)).upcase
    end

    def hex_xor_keys key1, key2
      (key1.to_i(16) ^ key2.to_i(16)).to_s(16).upcase
    end

    def hcmac_generate message, options = {}
      options[:key] || argument_error('supply a key')
      options = options.merge(mode: 'datecs')

      iv = SecureRandom.random_bytes(8)
      Base64.strict_encode64(iv + Base64.decode64(encrypt(Digest::SHA512.base64digest(message), options.merge(iv: to_hex(iv)))))
    end

    def hcmac_verify hcmac, exp_message, options = {}
      hcmac || argument_error("HCMAC must be present")
      options[:key] || argument_error('supply a key')
      options = options.merge(mode: 'datecs')

      hcmac_binary = Base64.decode64(hcmac)
      iv = hcmac_binary[0...8] || argument_error("HCMAC doesn't contain IV")
      mac = hcmac_binary[8..-1] || argument_error("HCMAC doesn't contain MAC")

      exp_sha512 = Digest::SHA512.base64digest(exp_message)
      act_sha512 = decrypt(Base64.encode64(mac), options.merge(iv: to_hex(iv)))

      InfoSwitch.log.debug({
        options: options,
        hcmac: hcmac,
        iv: to_hex(iv),
        mac: to_hex(mac),
        exp_message: exp_message,
        exp_sha512: exp_sha512,
        act_sha512: act_sha512
      }) if InfoSwitch.development_system?

      act_sha512 == exp_sha512
    end

    # if key is null, this will generate keys encrypted with key under "key_label""
    # if key is NOT null, this will generate keys encrypted under "key" which is assumed to be encrypted under "key_label"
    def generate_session_keys options = {}
      key = options.delete(:key) || argument_error('supply a key')
      format = options.delete(:key_format) || 'raw'

      request = {
        action: "generate-session-keys",
        key: key,
        key_format: format
      }

      response = api_call request

      response
    end

    # if key is null, this will generate keys encrypted with key under "key_label""
    # if key is NOT null, this will generate keys encrypted under "key" which is assumed to be encrypted under "key_label"
    def generate_keys_for_export options = {}
      our_key = options.delete(:our_key) || argument_error("supply an our_key")
      their_key = options.delete(:their_key)
      rsa_public_key = options.delete(:rsa_public_key)

      # supply some their_key if rsa key or their DSA key not given because jSecModule expects it
      their_key = our_key if !their_key && !rsa_public_key

      request = {
        action: "generate-tmk",
        our_key: our_key,
        their_key: their_key,
        rsa_public_key: rsa_public_key
      }

      rv = api_call request

      {
        our: rv['tmk_key'],
        their: rv['tmk_key_pos'],
        kcv: rv['tmk_key_kcv']
      }
    end

    def exchange_initial_secret options = {}
      kek_key = options.delete(:kek_key) || argument_error("supply a kek_key")
      rsa_public_key = options.delete(:rsa_public_key) || argument_error("supply a rsa_public_key")

      request = {
        action: "exchange-initial-secret",
        kek_key: kek_key,
        rsa_public_key: rsa_public_key
      }

      rv = api_call request

      {
        our: rv['our_key'],
        their: rv['their_key'],
        kcv: rv['key_kcv']
      }
    end

    def generate_mifare_master_key options = {}
      key = options.delete(:key) || argument_error('expected key key')

      request = {
        action: "generate-mifare-master-key",
        key: key,
      }

      rv = api_call request

      {
        our: rv['our_key'],
        their: rv['their_key'],
        kcv: rv['key_kcv'],
      }
    end

    def generate_mifare_session_keys options = {}
      key = options.delete(:key) || argument_error('expected key key')
      card_key = options.delete(:card_key) || argument_error('expected card_key key')
      card_payload = options.delete(:card_payload) || argument_error('expected card_payload key')

      request = {
        action: "generate-mifare-session-keys",
        key: key,
        card_key: card_key,
        card_payload: card_payload
      }

      rv = api_call request

      {
        our: rv['our_key'],
        their: rv['their_key'],
        kcv: rv['key_kcv'],
        card_payload: rv['card_payload']
      }
    end

    def translate_pin options = {}
      options = options.dup
      incoming_pan = options.delete(:incoming_pan) || argument_error('expected incoming_pan key')
      incoming_pin_block = options.delete(:incoming_pin_block) || argument_error('expected incoming_pin_block key')
      incoming_crypto_spec = Gateway::CryptoSpec[options.delete(:incoming_key) || argument_error('expected incoming_key key')]
      incoming_pin_format = options.delete(:incoming_pin_format) || argument_error('expected incoming_pin_format key')
      outgoing_pin_format = options.delete(:outgoing_pin_format) || argument_error('expected outgoing_pin_format key')
      outgoing_crypto_spec = Gateway::CryptoSpec[options.delete(:outgoing_key) || argument_error('expected outgoing key')]
      host = options.delete(:host) || host

      argument_error("interface of incoming_crypto_spec and outgoing_crypto_spec must be the same") unless incoming_crypto_spec.interface == outgoing_crypto_spec.interface

      request = {
        action: "translate-pin",
        interface: incoming_crypto_spec.interface,

        incoming_pan: incoming_pan,
        incoming_pin_block: incoming_pin_block,
        incoming_key: incoming_crypto_spec.to_jsecmodule_key,
        incoming_pin_format: incoming_pin_format,

        outgoing_key: outgoing_crypto_spec.to_jsecmodule_key,
        outgoing_pin_format: outgoing_pin_format
      }

      response = api_call request.merge(host: host)

      response['outgoing_pin_block']
    end

    def health_check
      rv = api_call(action: 'health-check')
      rv['clear']
    end

    def get_kcv key
      to_hex(from_base64(encrypt(to_base64(from_hex(ZERO_BLOCK)),
            mode: 'key-exchange', key: key)))[0...6]
    end

    def get_mifare_kcv key
      encrypt(AES_ZERO_BLOCK, iv: AES_ZERO_BLOCK, mode: 'mifare', key: key)[0...6]
    end

    module ClassMethods
      def digest value, options = {}
        # old digest
        # Digest::SHA512.base64digest digest_salt + value.to_s

        # jSecModule digest
        options = options.clone
        # default key's value matches with jSecModule's key in processDigestWithKnownValuesTest
        key = options.delete(:key) || digest_salt
        mode = options.delete(:mode) || 'hash-sha512-1'
        clear = value

        request = {
          action: "digest",
          key: key,
          mode: mode,
          clear: clear
        }
        response = api_call request
        response[:encrypted]
      end

      def default_data_crypto_spec
        @default_data_crypto_spec ||= Gateway::CryptoSpec[InfoSwitch.get_env('DEFAULT_DATA_KEY', "encdb_test")]
        @default_data_crypto_spec
      end

      def default_tmk_key_label
        @default_tmk_key_label ||= InfoSwitch.get_env 'DEFAULT_KEK', 'tmk_test'
      end

      def default_crypto_interface
        @default_crypto_interface ||= InfoSwitch.crypto_profile[:crypto_interface]
      end

      def host
        @host || InfoSwitch.get_env('CRYPTO_URL', ENV['GATEWAY_URL'] || 'https://jsecmodule.herokuapp.com')
      end

      def string_to_ksn str, options = {}
        key_idx = options[:key_idx]&.to_s || 'FFFF98765'
        argument_error "key_idx must be 9-long" unless key_idx.length == 9
        "#{key_idx}#{str.to_s[0..11].rjust(11, '0')}"
      end
    end

    include ClassMethods
    extend ClassMethods


    private

    def api_call hash
      interface = hash.delete(:interface) || default_crypto_interface
      api_host = hash.delete(:host) || host

      trx_start = Time.now.to_f

      response = Transporter::FaradayHttp[api_host + "/" + interface, body: hash.to_json]

      if InfoSwitch.env == :test
        Thread.current[:crypto_api_call_id] = SecureRandom.hex
        Thread.current[:crypto_api_call_request] = hash
        $infoswitch_crypto_request_count ||= 0; $infoswitch_crypto_request_count += 1
        $infoswitch_crypto_time_spent ||= 0.0; $infoswitch_crypto_time_spent += Time.now.to_f - trx_start
      end

      rv = JSON.parse response[:body]
      raise ServerError.new(rv["error"]) if rv["error"]

      rv.with_indifferent_access
    end

    def digest_salt
      InfoSwitch.get_env 'DIGEST_SALT', 'tmk_test:hEah/YMCV5KAEMcB/AR0irBTudIP7Fpo3muBB51Cy6Babhn8BgBVHuIBYjGepNN/nk5da0y15617Ojln/GtW4w=='
    end

    def argument_error string
      raise ArgumentError.new(string)
    end

    def key_base64_to_hex key
      key.split(/:/).map do |key_component|
        key_component = key_component.to_s
        if key_component =~ /\A[A-F0-9]*\Z/
          if key_component.length == 32
            hex_to_base64(key_component)
          end
        else
          key_component
        end
      end.
        join(':')
    end

    def key_hex_to_base64 key
      key.split(/:/).map do |key_component|
        key_component = key_component.to_s
        if key_component.length == 32
          hex_to_base64(key_component)
        else
          key_component
        end
      end.
        join(':')
    end

  end
end
