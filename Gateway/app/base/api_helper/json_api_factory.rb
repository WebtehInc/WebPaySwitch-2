module ApiHelper
  class JsonApiFactory
    extend ClassFunctional

    OPTIONAL_ATTRS = ['HTTP_CHD']

    def self.call roda_request, roda_response, options = {}
      unless options[:buffered_request]
        raw_request = roda_request.body.read
        unless options[:not_json] # heh :-)
          roda_response['Content-Type'] = 'application/json'
        end
      end

      JsonApi.new(
        raw:  raw_request,
        path: roda_request.path,
        http_authorization: roda_request.env['HTTP_AUTHORIZATION'],
        http_encryption: roda_request.env['HTTP_ENCRYPTION'],
        options: options.merge(get_custom_headers(roda_request))
      )
    end

    def self.for_tests auth_header, path, raw_request, options = {}
      JsonApi.new(
        raw:  raw_request,
        path: path,
        http_authorization: auth_header,
        http_encryption: nil,
        options: options
      )
    end

    def self.get_custom_headers raw_request
      options = {}
      OPTIONAL_ATTRS.each do |opt_attr|
        if raw_request.env.keys.include? opt_attr
          options[opt_attr.to_sym] = raw_request.env[opt_attr]
        end
      end

      options
    end
  end
end
