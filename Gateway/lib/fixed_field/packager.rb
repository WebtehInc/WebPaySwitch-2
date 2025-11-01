module FixedField
  class Packager
    include ValidationRaisable

    include Gateway::Helpers::IsoUtil

    attr_reader :defs, :regexp, :options

    alias_method :fl, :force_length


    def initialize defs = [], options = {}
      @defs = defs.freeze
      @options = options.freeze
      @regexp = (options[:regexp] || {}) || freeze
    end

    def build ary
      rv = ''

      defs.each_with_index do |d, idx|
        i = ary[idx]
        format, length = d[:format].downcase.split(/([a-z]+)([0-9]+)/)[1..-1]
        length = length.to_i

        val_err! idx, "insufficient fields left to consume" unless i
        val_err! idx, "unknown format #{format} in #{d[:format]}" unless ['b', 'n', 'a', 'an', 'ans'].include?(format)
        val_err! idx, "invalid length #{length} in #{d[:format]}" unless length > 0
        val_err! idx, "input '#{i}' is of wrong length, should be #{length} long, and is #{i.to_s.length} long" unless i.to_s.length == length

        regexp = validation_regexp(format, length: length)
        unless i.to_s =~ regexp
          val_err!(idx, "input '#{i}' does not match format '#{format}' with regexp #{regexp.source}")
        end

        rv << i.to_s
      end
      val_err! idx, "input has more data than the format definition, extra is: #{ary[defs.count..-1]}" if ary.count > defs.count

      rv
    end

    def parse string
      io = StringIO.new(string.to_s)
      rv = ArrayStructure.new([], defs)

      defs.each_with_index do |d, idx|
        format, length = d[:format].downcase.split(/([a-z]+)([0-9]+)/)[1..-1]
        length = length.to_i

        raise("string too short!") if io.eof?

        value = io.read(length)
        value = value.to_i if format == 'n'

        rv << value
      end

      raise("unconsumed characters left in string: #{io.read}") unless io.eof?

      rv
    end


    private


    def val_err! idx, error_msg
      user_msg = options[:message]
      validation_msg = "FieldIDX: #{idx} FieldDEF: #{defs[idx]}: #{error_msg}"
      validation_error([user_msg, validation_msg].compact.join(': '))
    end

    def validation_regexp format, options = {}
      length = options.delete(:length).try(:to_i)

      regexp_n = regexp[:n] || '0-9'
      regexp_a = regexp[:a] || 'a-zA-Z\+ \.\(\)'
      regexp_s = regexp[:s] || '\@\#\$\%\&\>\<\?'
      regexp_b = regexp[:b] || 'a-fA-F0-9'
      regexp_z = regexp[:z] || '=0-9\?'

      validation_regexp_str = '^['
      validation_regexp_str << regexp_n if format =~ /n/
      validation_regexp_str << regexp_a if format =~ /a/
      validation_regexp_str << regexp_s if format =~ /s/
      validation_regexp_str << regexp_b if format =~ /b/
      validation_regexp_str << regexp_z if format =~ /z/
      validation_regexp_str << ']'
      if length
        validation_regexp_str << "{#{length}}"
      else
        validation_regexp_str << "*"
      end
      validation_regexp_str << '$'

      Regexp.new(validation_regexp_str)
    end

  end
end
