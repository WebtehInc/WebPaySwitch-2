module Gateway::Helpers
  class Track2

    attr_reader :track2, :pan, :expiration_date, :service_code

    SERVICE_CODE_EMV_INDICATORS = ['2', '6']
    MIN_TRACK2_LENGTH = 10

    def initialize arg_track2
      return if arg_track2.to_s.length < MIN_TRACK2_LENGTH

      @track2 = coerce_track2_to_clean_format(arg_track2)
      split_track2 = @track2.to_s.split("=")
      return if split_track2.length != 2 # format is invalid

      left, right = split_track2

      return if left.length < 10 # left side is too short
      return if right.length < 7 # right side is too short

      @pan = left
      @expiration_date = right[0...4]
      @service_code = right[4..6]
      @emv_capable = SERVICE_CODE_EMV_INDICATORS.include?(service_code[0])
      @emv_tag57 = build_tag57 track2

      @valid = true
    end

    def self.from_emv_tag57 tag57
      raise ArgumentError.new("tag57 is too short") if tag57.to_s.length < MIN_TRACK2_LENGTH
      rv = tag57
      rv = rv[0...-1] if rv[-1] == 'F'
      rv = rv.gsub('D', '=')
      new(rv)
    end

    def valid?
      @valid
    end

    def to_emv_tag57
      @emv_tag57
    end

    def emv_capable?
      @emv_capable
    end


    private

    def build_tag57 track2
      rv = track2.gsub('=', 'D')
      rv = rv + "F" if rv.length % 2 == 1
      rv
    end

    def coerce_track2_to_clean_format arg_track2
      rv = arg_track2
      rv = rv[1..-1] if rv[0] == ';'
      rv = rv[0...-1] if rv[-1] == '?'
      rv
    end

  end
end
