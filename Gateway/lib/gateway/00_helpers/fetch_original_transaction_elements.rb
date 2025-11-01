module Gateway
  module Helpers
    class FetchOriginalTransactionElements
      extend ClassFunctional

      def self.call ot, options = {}
        return [nil, nil] unless ot

        prefix = options.delete(:prefix)
        request_label  = [prefix, 'request'].compact.join('/')
        response_label = [prefix, 'response'].compact.join('/')

        oreq = RawMessage.retrieve_last_iso_message ot,  request_label
        oresp = RawMessage.retrieve_last_iso_message ot, response_label

        [oreq, oresp]
      end

    end
  end
end
