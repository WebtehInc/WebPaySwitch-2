module Gateway::Helpers
  class IsoMsg

    ISO_FIELD_FOR_HEX_HEADER = 500
    ISO_FIELD_FOR_RAW_HEADER = 501

    class InvalidFormat < RuntimeError; end

    attr_accessor :header, :raw_header
    attr_accessor :acquirer
    attr_accessor :comment
    attr_writer :fields

    def to_json opts = {}
      if opts.is_a?(Hash)
        without_parsed = opts.delete(:without_parsed)
      end

      fields_to_h = fields.clone

      if without_parsed
        fields_to_h = fields_to_h.reject{|k, v| k.to_s =~ /_parsed/}
      end

      {
        header: header,
        raw_header: raw_header,
        acquirer: acquirer,
        comment: comment,
        fields: fields_to_h
      }.
        to_json(opts)
    end

    def self.from_json json
      h = JSON.parse(json)
      rv = new
      rv.header = h["header"]
      rv.raw_header = h["raw_header"]
      rv.acquirer = h["acquirer"]
      rv.comment = h["comment"]
      rv.fields = Hash[ h["fields"].
          map{|k, v| [ ( k.to_i == 0 && k != '0' ? k : k.to_i ), v ] }]
      rv
    end

    def clone
      rv = IsoMsg.new
      rv.header = header
      rv.raw_header = raw_header
      rv.acquirer = acquirer
      rv.comment = comment
      rv.fields = fields.try(:clone)
      rv
    end

    delegate :empty?, :delete, :slice, :dig, to: :fields


    def [] key
      fields[key]
    end

    def []= key, value
      fields[key] = value
    end

    def fields
      @fields ||= {}
    end

    def set_parsed(k, v)
      fields["#{k}_parsed"] = v
    end

    def get_parsed(k)
      fields["#{k}_parsed"]
    end

    def parsed_fields
      fields.filter{|k, v| k.to_s =~ /_parsed/}
    end

    # <isomsg>
    #   <!-- org.jpos.iso.packager.XMLPackager -->
    #   <header>6000000000</header>
    #   <field id="0" value="0110"/>
    #   <field id="3" value="300000"/>
    #   <field id="4" value="000000043170"/>
    #   <field id="11" value="000236"/>
    #   <field id="12" value="124927"/>
    #   <field id="13" value="0605"/>
    #   <field id="22" value="022"/>
    #   <field id="24" value="003"/>
    #   <field id="25" value="00"/>
    #   <field id="35" value="123456789012345=0508123456789"/>
    #   <field id="37" value="980563      "/>
    #   <field id="38" value="664678"/>
    #   <field id="39" value="00"/>
    #   <field id="41" value="29110001"/>
    #   <field id="42" value="000000000100001"/>
    #   <field id="49" value="840"/>
    #   <field id="62" value="062881"/>
    # </isomsg>
    def pack(options = {})
      id = options.delete(:id)

      if id
        rv = "<isomsg id=\"#{id}\">\n"
      else
        rv = "<isomsg>\n"
        rv << "  <!-- InfoSwitch::IsoMsg -->\n"
      end

      rv << "  <!-- #{CGI.escape_html(comment.to_s)} -->\n" if comment
      rv << "  <header>#{CGI.escape_html(header.to_s)}</header>\n" if header
      rv << "  <raw_header>#{CGI.escape_html(raw_header.to_s)}</raw_header>\n" if raw_header

      fields.each do |k, v|
        next if k.to_s =~ /_parsed/
        rv << "  <field id=\"#{k.to_s}\" value=\"#{CGI.escape_html(v.to_s)}\" />\n"
      end
      rv << "  <field id=\"#{ISO_FIELD_FOR_HEX_HEADER}\" value=\"#{CGI.escape_html(header)}\" />\n" if header
      rv << "  <field id=\"#{ISO_FIELD_FOR_RAW_HEADER}\" value=\"#{CGI.escape_html(raw_header)}\" />\n" if raw_header

      rv << "</isomsg>\n"
      rv
    end

    def to_s
      super + " " + fields.to_s
    end

    # {"header"=>"6000000000",
    #   "field"=>
    #     [{"id"=>"0", "value"=>"0110"},
    #       {"id"=>"3", "value"=>"300000"},
    #       {"id"=>"4", "value"=>"000000043170"},
    #       {"id"=>"11", "value"=>"000236"},
    #       {"id"=>"12", "value"=>"124927"},
    #       {"id"=>"13", "value"=>"0605"},
    #       {"id"=>"22", "value"=>"022"},
    #       {"id"=>"24", "value"=>"003"},
    #       {"id"=>"25", "value"=>"00"},
    #       {"id"=>"35", "value"=>"123456789012345=0508123456789"},
    #       {"id"=>"37", "value"=>"732067      "},
    #       {"id"=>"38", "value"=>"857147"},
    #       {"id"=>"39", "value"=>"00"},
    #       {"id"=>"41", "value"=>"29110001"},
    #       {"id"=>"42", "value"=>"000000000100001"},
    #       {"id"=>"49", "value"=>"840"},
    #       {"id"=>"62", "value"=>"062881"}]}
    def unpack xml
      rv = Hash.from_xml xml

      isomsg = rv['isomsg'] || raise(InvalidFormat.new("IsoMsg not valid without isomsg root"))
      self.header = isomsg['header']

      # strange quirk in the way XML parser works, the iterator needs work
      raise ArgumentError.new("unsupported msgs of less than 2 fields counting MTI") if isomsg['field'].count < 2

      isomsg['field'].each do |field|
        field_id = field['id'].to_i

        if field_id == 0
          self.mti = field['value']
        else
          fields[field_id] = field['value']
        end
      end

      self
    end

    def mti
      fields[0]
    end

    def mti= arg
      fields[0] = arg
    end

    def self.test_xml
      <<XML
  <isomsg>
     <field id="0" value="0100"/>
     <field id="3" value="300000"/>
     <field id="4" value="000000043170"/>
     <field id="11" value="000236"/>
     <field id="12" value="124927"/>
     <field id="13" value="0605"/>
     <field id="22" value="022"/>
     <field id="24" value="003"/>
     <field id="25" value="00"/>
     <field id="35" value="123456789012345=0508123456789"/>
     <field id="41" value="29110001"/>
     <field id="42" value="000000000100001"/>
     <field id="49" value="840"/>
     <field id="62" value="062881"/>
  </isomsg>
XML
    end

  end
end
