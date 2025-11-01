module ValidatorHelpers

  def call attr, options = {}
    if options[:regexp]
      valid_regexp(attr, options)
    else
      only_normal_characters(attr, options)
    end

    valid_length(attr, options)
  end

  def valid_regexp attr, options = {}
    regexp = options[:regexp]
    message = options[:message] || "has invalid format, expected #{regexp}"

    if InfoSwitch.development_system?
      self_help_url = "https://www.rubyguides.com/2015/06/ruby-regex/"
      if "abc\0abc" =~ regexp
        raise ArgumentError.new(":regexp argument #{regexp} is wrong, did you enclose it in \\A..\\Z ? - #{self_help_url}")
      end
      if '0' =~ regexp || 'a' =~ regexp || 'A' =~ regexp
        raise ArgumentError.new(":regexp argument #{regexp} is wrong, did you add repeating modifiers? (ie '+', '.', '{..}') - #{self_help_url}")
      end
    end

    str = obj.send(attr).to_s
    obj.errors.add(attr, message) unless str =~ regexp
  end

  def valid_length attr, options = {}
    length_eq = options.delete(:length_eq)
    length_lte = options.delete(:length_lte)

    if length_eq
      obj.errors.add(attr, "is invalid length, expected #{length_eq}") unless obj.send(attr).to_s.length == length_eq
    end

    if length_lte
      obj.errors.add(attr, "is invalid length, expected <= #{length_lte}") unless obj.send(attr).to_s.length <= length_lte
    end
  end

  def only_normal_characters attr, options = {}
    allow_chars = options[:allow] || ''

    if options[:strict]
      base_regexp = 'a-zA-Z0-9' + allow_chars
      obj.errors.add(attr, "contains invalid characters") unless obj.send(attr).to_s =~ /^[#{base_regexp}]*$/
    elsif options[:only_integer]
      base_regexp = '0-9' + allow_chars
      obj.errors.add(attr, "must be an integer") unless obj.send(attr).to_s =~ /^[#{base_regexp}]*$/
    else
      base_regexp = 'a-zA-Z0-9 \.' + allow_chars
      obj.errors.add(attr, "contains invalid characters") unless obj.send(attr).to_s =~ /^[#{base_regexp}]*$/
    end
  end

end
