module ApiExchangeMocks
  module SpecHelper
    extend ActiveSupport::Concern

    included do
      before(:each) do
        $faked_api_exchange ||= []
      end
      after(:each) do
        if $faked_api_exchange&.any?
          flunked_api_exchanges = $faked_api_exchange.clone
          $faked_api_exchange = nil
          raise("following api exchanges are still in queue for #{@NAME}: #{flunked_api_exchanges}")
        end
      end
    end

    def api_exchange
      $faked_api_exchange ||= []
      $faked_api_exchange
    end

    def api_exchange= arg
      $faked_api_exchange = arg
    end

    def stub_encode_pin options = {}
      exp_url = options.delete(:url)

      validator = lambda do |request|
        act_url = request[:url]
        assert_equal exp_url, act_url, 'url is off'

        body = JSON.parse(request[:body]).with_indifferent_access
        assert_equal 'translate-pin', body[:action], 'wrong crypto api call, a factory error?'
      end

      api_exchange << {
        request_validator: validator,
        response: '{"outgoing_pin_block":"22bb470c87fb073d","action":"translate-pin"}'
      }
    end

  end
end
