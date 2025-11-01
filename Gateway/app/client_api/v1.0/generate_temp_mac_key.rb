module ClientApi::V10
  class GenerateTempMacKey
    extend ClassFunctional
    include ValidationRaisable


    def self.call arg_request
      ApiHelper::Wrapper.call(self, arg_request){ |ctx| __call(ctx, arg_request)}
    end


    private

    def self.__call ctx, arg_request
      t = ApiHelper::TerminalFromAuthenticityToken[ctx, arg_request[:authenticity_token]]
      mac_key = t.generate_temp_mac_key(key_format: arg_request[:key_format])

      rv = {
        status: 'approved',
        uuid: mac_key[:mac_key_uid],
        key: mac_key[:mac_key_pos]
      }

      ctx.response = rv
      ctx
    end

  end
end
