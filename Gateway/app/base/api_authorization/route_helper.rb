module ApiAuthorization
  class RouteHelper
    extend ClassFunctional
    include ValidationRaisable

    extend Gateway::Helpers::IsoUtil

    def self.call response, json_api, authorizer_rv
      return nil if response.body.present?
      return render_decline(401, response, authorizer_rv.response) unless authorizer_rv.ok?
      json_api_opts = json_api[:options]

      begin
        raw_request = ApiEncryption::Decoder[json_api, authorizer_rv]
      rescue ValidationRaisable::ValidationError => e
        log_error(e, json_api, authorizer_rv)
        return render_decline(401, response, status: 'declined', error: e.message)
      end

      if json_api_opts[:buffered_request] or json_api_opts[:not_json]
        response = catch(:halt){yield}
        return encrypt_roda_response(json_api, authorizer_rv, response)
      end

      begin
        json = JSON.parse(raw_request).with_indifferent_access
        json['custom'] = {} if json['custom']&.empty?
        json['custom']&.merge!(json_api['options'])
      rescue JSON::ParserError => e
        log_error(e, json_api, authorizer_rv)
        return render_decline(400, response, status: 'declined', error: "Invalid JSON format")
      end

      response = catch(:halt){yield(json)}
      return encrypt_roda_response(json_api, authorizer_rv, response)

    rescue Exception => e
      log_error(e, json_api, authorizer_rv)
      raise(e)
    end


    private


    # A seriously ugly maneuver to have to do, not sure if it is worth it,
    # we're intercepting an ugly maneuver from roda - making a throw out of a block,
    # in order to encrypt the response, I'm not super excited about this
    #
    # The yielded block sometimes returns a response array of 3 elements (rack?)
    # sometimes just a string, when it returns a string it just returns a string,
    # when it "returns" a 3-length rack array it actually throws that array with :halt
    # and we catch it, process it, and rethrow it
    #
    # Update: for whatever reason when response is an array, the body element of it
    # (element[2]) if also an array - so Encoders need to take that into account.
    #
    # When debugging, go through these issues:
    #   https://github.com/info-sig/InfoSwitch/issues/339
    #
    def self.encrypt_roda_response json_api, authorizer_rv, response
      roda_response_debug('encrypt_roda_response 1 response=', response)
      if response.is_a?(String)
        response = ApiEncryption::Encoder[json_api, authorizer_rv, response]
        roda_response_debug('encrypt_roda_response 2 response=', response)
        roda_response_debug('encrypt_roda_response 2 to_hex(response)=', to_hex(response))

      elsif response.is_a?(Array)
        if response.length == 3
          clear_body = response[2]
          encrypted_body = ApiEncryption::Encoder[json_api, authorizer_rv, clear_body]

          response[1]['Content-Length'] = encrypted_body.map{|x| x.bytesize}.sum if response.dig(1, 'Content-Length')
          response[2] = encrypted_body

          roda_response_debug('encrypt_roda_response 3 response=', response)
          roda_response_debug('encrypt_roda_response 3 to_hex(encrypted_body)=', encrypted_body.map{|s| to_hex(s)})
          throw(:halt, response)

        else
          raise("Didn't expect roda_response of array of size #{response.length} #{response.inspect}")
        end

      elsif response == false
        return # not matched

      else
        raise("Didn't expect roda_response of class #{response.class} #{response.inspect}")

      end

      response
    end

    def self.roda_response_debug location, object
      return unless ENV['RODA_RESPONSE_DEBUG']
      puts("ApiAuthorization::RouteHelper#roda_response_debug #{location} '#{object.inspect}'")
    end

    def self.log_error e, json_api, authorizer_rv
      Event.exception(e, terminal_id: authorizer_rv.to_h[:terminal]&.id)
    end

    def self.render_decline http_code, response, response_object
      authorizer_response_json = response_object.to_json

      response.status = http_code
      response.write authorizer_response_json
      InfoSwitch.log.debug "AUTHORIZER DECLINE: " + authorizer_response_json
      response.finish
    end

  end
end
