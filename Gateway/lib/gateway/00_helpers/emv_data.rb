module Gateway::Helpers
  class EmvData < HashWithIndifferentAccess

    class InvalidDataElement < RuntimeError; end

    # merge your custom tags with this list if needed,
    # standard tags are stored in config/emv_tags.yml
    def self.tag_definitions
      # This code is not from untrusted source, so
      # rubocop:disable Security/YAMLLoad
      @tag_definitions ||= YAML.load(File.read "#{::InfoSwitch.root}/config/emv_tags.yml")
      # rubocop:enable Security/YAMLLoad
    end

    def self.tags
      @tags ||= tag_definitions.keys
    end

    def to_ber_tlv options = {}
      only = options.delete(:only) || self.keys
      except = options.delete(:except) || []

      tags_for_export = only - except

      tags_for_export.map do |tag|
        build_single_ber_tlv_tag tag
      end.
        join.
        upcase
    end

    def self.from_ber_tlv input_ber_tlv
      rv = new
      ber_tlv = input_ber_tlv.dup
      idx = 0

      until ber_tlv.empty?
        current_tag = rv.get_tag_from_beginning_of_string ber_tlv
        shift_string! ber_tlv, current_tag.length; idx += current_tag.length
        current_tag_length = shift_string!(ber_tlv, 2).to_i(16)*2; idx += 2
        current_tag_value = shift_string!(ber_tlv, current_tag_length); idx += current_tag_length

        # Rails.logger.debug "   parsed #{current_tag} (length #{current_tag_length}): #{current_tag_value}"
        rv[current_tag] = current_tag_value
      end

      rv
    end

    def get_tag_from_beginning_of_string string
      if tag = self.class.tags.detect{|t| string.start_with? t }
        tag
      else
        # black magic, seriously
        # no joke
        # honest
        tag = if string =~ /^DF8[12]/
                string[0...6]
              elsif string =~ /^[59BD]F/
                string[0...4]
              else
                string[0...2]
              end

        Event.log_and_go(severity: 'warn') do
          @__raised_events = true
          raise Helpers::EmvData::InvalidDataElement, "I seem to have found an unknown tag #{tag} at #{string[0...10]}..."
        end unless @__raised_events

        tag
      end
    end


    private

    def build_single_ber_tlv_tag tag
      value = self[tag]
      raise InvalidDataElement, "EMV tag #{tag} should be in hexadecimal form" if value.length.odd?

      tag +
        ber_tlv_length(value) +
        value
    end

    def ber_tlv_length value
      (value.to_s.length.to_i / 2).to_s(16).rjust(2, '0')
    end

    # will change string!
    def self.shift_string! string, number_of_characters
      rv = string[0...number_of_characters]
      string[0...number_of_characters] = ''
      rv
    end
    delegate :shift_string!, to: 'self.class'

  end
end
