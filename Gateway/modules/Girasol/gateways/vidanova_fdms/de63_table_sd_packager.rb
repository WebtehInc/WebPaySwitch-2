class Girasol::VidanovaFdms
  class De63TableSDPackager

    extend Gateway::Helpers::IsoUtil

    class << self
      alias_method :fl, :force_length
    end

    def self.parse de63_sd
      return {} unless de63_sd

      io = StringIO.new(de63_sd)

      rv = {}
      begin
        key = io.read(2)
        len = io.read(3).to_i
        value = io.read(len)

        rv[key] = value
      end until io.eof?

      rv
    end

    def self.build de63_sd_h
      return nil unless de63_sd_h

      rv = ''
      de63_sd_h.each do |k, v|
        v = v.to_s
        rv += fl(k.to_s, 2)
        rv += fl(v.length, 3)
        rv += v
      end

      rv.upcase
    end

  end
end
