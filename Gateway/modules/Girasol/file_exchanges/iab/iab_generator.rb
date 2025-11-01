module Gateway
  class IabGenerator < Struct.new(:line_no, :defs)

    class ValidationError < RuntimeError; end

    def call input
      rv = ''
      defs.each_with_index do |d, idx|
        i = input[idx]
        format, length = d[:format].split(/([a-z]+)([0-9]+)/)[1..-1]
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
      val_err! idx, "input has more data than the format definition, extra is: #{input[defs.count..-1]}" if input.count > defs.count

      rv
    end


    private

    def debug?
      InfoSwitch.env != :production
    end

    def val_err! idx, msg
      raise ValidationError.new(
        "LINE: #{line_no} FieldIDX: #{idx} FieldDEF: #{defs[idx]}: #{msg}"
      )
    end

    def validation_regexp format, options = {}
      length = options.delete(:length).try(:to_i)

      if format == 'b'
        validation_regexp_str = '.'
      else
        validation_regexp_str = '^['
        validation_regexp_str << '0-9' if format =~ /n/
        validation_regexp_str << 'a-zA-Z\+ \.\-\(\)' if format =~ /a/
        validation_regexp_str << '\=\@\#\$\%\&\>\<\?\\\/' if format =~ /s/
        validation_regexp_str << '=0-9\?' if format =~ /z/
        validation_regexp_str << ']'
      end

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
