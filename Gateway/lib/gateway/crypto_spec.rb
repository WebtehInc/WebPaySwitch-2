module Gateway
  # key object is created from string, which is sither url or label
  # it contains key and information how to use the key
  class CryptoSpec
    attr_accessor :interface, :key_label, :mode, :iv, :dukpt_ksn, :dukptd_ksn

    def self.from_string string_key
      new_key = CryptoSpec.new

      # empty, go with defaults
      if !string_key.present?
        raise ArgumentError.new("CryptoSpec object requires a key in form of a non-empty String, while empty #{string_key.class} object was provided")
      elsif string_key =~ %r{://}
        return new_key.load_new_key string_key
      else
        return new_key.load_old_key string_key
      end
    end

    def to_s
      rv = "#{interface}://#{key_label}"
      attributes_counter = 0

      add_attribute = lambda do |label, attribute|
        rv += attributes_counter > 0 ? "&" : "?"
        attributes_counter += 1
        rv += "#{label}=#{attribute}"
      end

      if @mode
        add_attribute['mode', @mode]
      end
      if @iv
        add_attribute['iv', @iv]
      end
      if @dukpt_ksn
        add_attribute['dukpt_ksn', @dukpt_ksn]
      end
      if @dukptd_ksn
        add_attribute['dukptd_ksn', @dukptd_ksn]
      end
      rv
    end

    def ksn
      dukpt_ksn || dukptd_ksn
    end

    def self.[](spec_string)
      return from_string spec_string
    end

    def ==(other)
      to_s == other.to_s
    end

    def internal_key_spec purpose
      rv = InfoSwitch.get_env "INTERNAL_#{@interface.upcase.underscore}_#{purpose.upcase}", "bdk_test"
      rv = self.class.from_string(rv)
      rv.interface = interface
      rv
    end

    # parse key in the form of uri crypto://encdb_test?mode=data
    def load_new_key string_key
      if string_key =~ %r{://}
        @interface, label_and_options = string_key.split('://')
      else
        raise "Expected load_new_key to always start with interface://, got #{string_key}"
      end

      if label_and_options =~ /\?/
        @key_label, options = label_and_options.split(/(\?.*)/)
        options = options[1..-1]
        load_options options
      else
        @key_label = label_and_options
      end

      if @key_label =~ /#/
        raise ArgumentError.new("This is some kind of combined legacy and new notation, forbidden use of # qualifiers in new notation, got #{string_key}")
      end

      self
    end

    def load_options options_string
      options = CGI.parse(options_string)
      @mode = options["mode"][0] if options["mode"]
      @iv = options["iv"][0] if options["iv"]
      @dukpt_ksn = options["dukpt_ksn"][0] if options["dukpt_ksn"]
      @dukptd_ksn = options["dukptd_ksn"][0] if options["dukptd_ksn"]
    end

    def to_jsecmodule_key
      rv = key_label
      if dukpt_ksn
        rv += "#dukpt_#{dukpt_ksn}"
      elsif dukptd_ksn
        rv += "#dukptd_#{dukptd_ksn}"
      end
      rv
    end

    def to_crypto_args opts = {}
      key = opts.delete(:key) || :key
      {
        interface: interface,
        key.to_sym => to_jsecmodule_key,
        iv: iv,
        mode: mode
      }.
        compact
    end

    # just key_label
    def load_old_key string_key
      @interface = "crypto"
      @key_label = string_key

      if @key_label =~ /\?/ || @key_label =~ /&/
        raise ArgumentError.new("This is some kind of combined legacy and new notation, forbidden use of URI-style params in old notation, got #{string_key}")
      end

      if @key_label =~ /#dukpt_/
        @key_label, raw_dukpt_ksn = @key_label.split(/#/)
        @dukpt_ksn = raw_dukpt_ksn.gsub('dukpt_', '')
      elsif @key_label =~ /#dukptd_/
        @key_label, raw_dukptd_ksn = @key_label.split(/#/)
        @dukptd_ksn = raw_dukptd_ksn.gsub('dukptd_', '')
      elsif @key_label =~ /#/
        raise "We have some kind of legacy # key qualifier (like #dukpt_), but it is unrecognized"
      end

      self
    end
  end
end
