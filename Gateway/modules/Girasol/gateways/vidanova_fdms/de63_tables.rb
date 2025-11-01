class Girasol::VidanovaFdms
  class De63Tables

    extend Gateway::Helpers::IsoUtil

    class << self
      alias_method :fl, :force_length
    end

    def self.parse de63
      return {} unless de63

      io = StringIO.new(de63)

      rv = {}
      begin
        len = io.read(4).to_i
        key = from_hex(io.read(4))
        value = io.read(len*2-4)

        rv[key] = from_hex(value)
      end until io.eof?

      rv
    end

    def self.build de63_h
      return nil unless de63_h

      rv = ''
      de63_h.each do |k, v|
        hex_v = to_hex(v)
        rv += fl(hex_v.length/2+2, 4)
        rv += to_hex(k)
        rv += hex_v
      end

      rv.upcase
    end

  end
end
