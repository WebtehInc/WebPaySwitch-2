module Gateway::Helpers
  class MockCrypto

    include Gateway::Helpers::IsoUtil


    def encode_pin options = {}
      pan = options.delete(:pan) || throw('pan expected')
      pin = options.delete(:pin) || throw('pin expected')
      key = options.delete(:key)
      pin_format = options.delete(:pin_format) || 'ISO0'

      clear_pin_block = nil

      # https://en.wikipedia.org/wiki/ISO_9564#Basic_principles
      case pin_format
        when 'ISO0'
          plain_pin_field = '0' + pin.length.to_s + pin + 'F' * (14-pin.length)
          account_field = '0000' + pan[-13...-1]

          clear_pin_block = xor_hex plain_pin_field, account_field
        else
          raise "unsupported PIN block format: #{pin_format}"
      end

      return clear_pin_block unless key

      key = resolve_key(key)

      cipher = OpenSSL::Cipher.new("des-ede")
      cipher.encrypt
      cipher.key = from_hex(key)[0...16]
      cipher.padding = 0 # Padding is enabled by default o_O

      pin_block = cipher.update(from_hex(clear_pin_block)) << cipher.final

      return to_hex(pin_block)[0...16]
    end

    def get_key(key_label)
      case key_label.to_sym
        when :encdb_test
          '1C8694153E5E62B919048F4FF8AB7967'
        when :tmk_test
          '75648C4908CE206D513EF2AE5D3BB0C2'
        else
          nil
      end
    end


    private

    def resolve_key key
      key_chain = key.split(/:/)

      rv = nil
      key_chain.each do |k|
        k = resolve_key_mess(k)
        rv = k and next unless rv

        # decrypt k using rv
        cipher = OpenSSL::Cipher.new("des-ede")
        cipher.decrypt
        cipher.key = from_hex(rv)[0...16]
        cipher.padding = 0 # Padding is enabled by default o_O

        rv = to_hex( cipher.update(from_hex(k)) << cipher.final )
      end

      rv
    end

    def resolve_key_mess key
      stored_key = get_key(key)
      key = stored_key if stored_key

      rv = nil

      if [24, 32].include?(key.length)
        if key =~ /[0-9A-Fa-f]{#{key.length}}/
          rv = key
        else
          rv = to_hex(from_base64(key))
        end
      else
        raise "don't know what to do with key '#{key}' of length #{key.length}"
      end

      rv
    end

    def xor_hex x1, x2
      to_hex(
        (
          from_hex(x1).split(//).map(&:ord).zip(from_hex(x2).split(//).map(&:ord)).
            map{|a, b| a ^ b }
        ).map(&:chr).join
      )
    end

  end
end
