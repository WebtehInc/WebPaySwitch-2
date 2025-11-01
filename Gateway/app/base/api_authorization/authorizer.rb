module ApiAuthorization
  class Authorizer
    extend ClassFunctional
    include ValidationRaisable

    AUTHENTICATION_METHODS = {
      'InfoSwitch-HMAC-SHA512-fixed' => Authenticator::InfoSwitchHmacSha512Fixed,
      'InfoSwitch-HCMAC-DES-SHA512'  => Authenticator::InfoSwitchHcmacDesSha512,
      'InfoSwitch-HCMAC-DES-SHA512-temp'  => Authenticator::InfoSwitchHcmacDesSha512Temp,
      'InfoSwitch-DUKPT-HCMAC-DES-SHA512' => Authenticator::InfoSwitchDukptHcmacDesSha512.new,
      'InfoSwitch-DUKPTD-HCMAC-DES-SHA512' => Authenticator::InfoSwitchDukptHcmacDesSha512.new(dukptd: true),
    }

    def self.mock_authorization_header resolver, authenticity_token, path, raw_request, options = {}
      authentication_method = options[:authentication_method] || 'InfoSwitch-HMAC-SHA512-fixed'
      authenticity_token = authenticity_token.to_s
      bad_digest = options[:bad_digest] || 'abc'

      bad_authorization_header = [
        authentication_method,
        authenticity_token,
        bad_digest
      ].join(" ")
      json_api = ApiHelper::JsonApiFactory.for_tests(bad_authorization_header, path, raw_request)

      authorizer = call json_api, resolver, { test_run: true }.merge(options)
      digest = authorizer.calculated_digest

      # good_authorization_header =
      [
        authentication_method,
        authenticity_token,
        digest
      ].join(" ")
    end

    def self.call json_api, resolver, options = {}
      # make sure no funny data enters here
      resolver_rv = {}
      raise ArgumentError.new('json_api object is unexpected!') unless json_api.is_a?(ApiHelper::JsonApi)
      raise ArgumentError.new('resolver object is unexpected!') unless resolver.respond_to?(:call)
      authorization_header = json_api[:http_authorization].to_s
      raw_request = json_api[:raw].to_s
      path = json_api[:path].to_s
      test_run = options.delete(:test_run)

      # parse the Authorization: header
      authentication_method, authenticity_token, req_digest, req_random = authorization_header.split(/ +/)
      authenticator = AUTHENTICATION_METHODS[authentication_method] || validation_error("Unknown authentication method")

      InfoSwitch.log.debug "HTTP AUTHORIZATION: " + authorization_header.inspect + " (#{[authentication_method, authenticity_token, req_digest, req_random].inspect})"

      resolver_rv = resolver.call(authenticity_token)

      if req_random
        act_message = [path, req_random].join("\n")
      else
        act_message = [path, raw_request.to_s].join("\n")
      end
      authenticator_rv = authenticator[resolver_rv, act_message, req_digest]

      calculated_digest = authenticator_rv[:digest]
      clear_for_digest  = authenticator_rv[:clear]

      validation_error(authenticator_rv[:result]) unless authenticator_rv[:result] == 'approved'

      ApiAuthorization::Result[
        resolver_rv.merge(
          status: 'ok',
          calculated_digest: calculated_digest,
        )
      ]
    rescue ValidationRaisable::ValidationError => e
      Event.exception(e, severity: 'warn') unless test_run

      rv = ApiAuthorization::Result[
        resolver_rv.merge!(
          status: 'error',
          error: e.message,
          calculated_digest: calculated_digest,
          digest_hint: clear_for_digest
        )
      ]

      rv
    end

  end
end
