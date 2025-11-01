module AppCallback::KeyScheme
  class SimpleDukpt
    # NOTE: always keep callbacks ClassFunctional => and if necessary do an explicit new.action(ctx)
    # if some action needs to be executed that requires an internal state - or extract complex logic
    # into a functional class
    extend ClassFunctional
    extend AppCallback::Helpers

    AppCallback.registry.add('KeyScheme::SimpleDukpt' => self)

    def self.call callback_request
      case callback_request[:action]
        when 'gateway/translate-pin'
          return translate_pin(callback_request)
        else
          return false
      end
    end


    # =======================================================================
    #                          CALLBACKS
    # =======================================================================

    def self.translate_pin cb_request
      ctx = cb_request.ctx
      pos_key = cb_request[:args][0]

      ksn = ctx.request[:dukpt_ksn]

      unless ksn
        return decline(ctx, ResponseCode::RC_VALIDATION_ERROR.with(append: 'dukpt_ksn argument is missing in POS request'))
      end

      unless ksn.length == 20
        return decline(ctx, ResponseCode::RC_VALIDATION_ERROR.with(append: 'dukpt_ksn argument is malformed'))
      end

      crypto_spec = Gateway::CryptoSpec[pos_key]
      crypto_spec.dukpt_ksn = ksn

      AppCallback::Response.factory(ctx,
        status: 'approved',
        translate_pin_options: {
          incoming_key: crypto_spec.to_s,
          incoming_pin_format: "ISO0",
        }
      )
    end

  end
end
