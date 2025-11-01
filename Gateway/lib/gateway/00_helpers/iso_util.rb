module Gateway::Helpers
  module IsoUtil

    def force_length! obj, length
      if obj.to_s.length != length
        raise "Object '#{obj.to_s}' is of length #{obj.to_s.length} and should be #{length}"
      end
      force_length obj, length
    end

    def force_length obj, length
      if obj.is_a?(String)
        obj.ljust(length)[0...length]
      elsif obj.is_a?(Integer)
        obj.to_s.rjust(length, '0')[0...length]
      elsif obj.is_a?(BigDecimal)
        obj.to_s('F').rjust(length, '0')[0...length]
      else
        puts caller.join("\n")
        raise "unknown object class #{obj.class} of '#{obj.inspect}'"
      end
    end

    def to_date date
      if date.is_a? String
        DateTime.parse date
      else # date is a Date
        date
      end
    end

    def to_hex bytes
      bytes.unpack('H*').first
    end

    def from_hex hex
      [hex].pack('H*')
    end

    def to_bitmap bytes
      bytes.scan(Regexp.new(".", Regexp::MULTILINE)).map{|b| b.ord.to_s(2).rjust(8, "0")}.join
    end

    def from_bitmap bitmap
      bitmap.scan(Regexp.new(".{8}", Regexp::MULTILINE)).map{|b| b.to_i(2).chr}.join
    end

    def to_base64(arg)
      arg ? Base64.strict_encode64(arg.to_s) : nil
    end

    def from_base64(arg)
      arg ? Base64.decode64(arg.to_s) : nil
    end

    def hex_to_base64(arg)
      to_base64(from_hex(arg))
    end

    def base64_to_hex(arg)
      to_hex(from_base64(arg))
    end


    extend self
  end
end
