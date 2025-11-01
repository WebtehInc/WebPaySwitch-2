module Common
  class TerminalAcquiringAccountValidator < Struct.new(:obj)
    include Functional
    include ValidatorHelpers

    TerminalAcquiringAccount.hook_registry.add('Common::TacqHooks' => self)

    def self.validate obj
      acq = obj&.acquirer
      validator = new(obj)

      case acq&.gateway
        when 'GwXmlSim'
          validator[:tid, length_eq: 8]
          validator[:mid, length_lte: 15]
          validator[:mcc, length_eq: 4]
          validator[:name]
          validator[:city]
          validator[:country, length_eq: 2]
          validator[:postal_code]
          validator[:address]
        when 'GwXmlSim2'
          validator[:tid, length_eq: 8]
          validator[:mid, length_lte: 15]
          validator[:mcc, length_eq: 4]
          validator[:name]
          validator[:city]
          validator[:country, length_eq: 2]
          validator[:postal_code]
          validator[:address]
      end
    end



    protected

    def call attr, options = {}
      only_normal_characters(attr)
      valid_length(attr, options)
    end

  end
end
