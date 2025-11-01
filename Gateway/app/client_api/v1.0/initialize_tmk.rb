module ClientApi::V10
  class InitializeTmk
    extend ClassFunctional
    include ValidationRaisable


    def self.mock_object options = {}
      terminal = options.delete(:terminal)
      authenticity_token = options.delete(:authenticity_token) || terminal.try(:authenticity_token) || Terminal::TEST_AUTHENTICITY_TOKEN
      rsa = options.delete(:rsa)

      if rsa
        mode = 'rsa'
        rsa_key = OpenSSL::PKey::RSA.new(2048)
        rsa_public_key = Base64.encode64(rsa_key.public_key.to_der)
      end

      {
        application_version: '1.0 Blue Penguin',
        authenticity_token: authenticity_token,

        mode: mode,
        rsa_public_key: rsa_public_key,

        __rsa_key: rsa_key # hackish, for asserting in tests
      }
    end

    def self.call arg_request
      ApiHelper::Wrapper.call(self, arg_request){ |ctx| __call(ctx, arg_request)}
    end


    private

    def self.__call ctx, arg_request
      ApiHelper::TerminalFromAuthenticityToken[ctx, arg_request[:authenticity_token]]

      ctx = AppCallback::RunAll[ctx, callback: 'commit']

      ctx.response || validation_error("Terminal configuration error or invalid :profile '#{ctx.request[:profile]}' provided. No callback associated.")
      ctx
    end

  end
end
