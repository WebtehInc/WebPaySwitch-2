class Girasol::VidanovaFdms
  class De63VariablePartPackager

    extend Gateway::Helpers::IsoUtil

    class << self
      alias_method :fl, :force_length
    end

    FIELD_SEPARATOR = from_hex("1C")

    def self.parse de63
      return {} unless de63

      Hash[
        de63.
        split(FIELD_SEPARATOR).
        map{|x| [x[0...2], x[2..-1]]}
      ]
    end

    def self.build de63_h
      return nil unless de63_h

      de63_h.map{|k, v| k+v}.join(FIELD_SEPARATOR)
    end

  end
end
