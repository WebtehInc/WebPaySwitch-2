module AppCallback::KeyScheme
  class SessionKeys
    # NOTE: always keep callbacks ClassFunctional => and if necessary do an explicit new.action(ctx)
    # if some action needs to be executed that requires an internal state - or extract complex logic
    # into a functional class
    extend ClassFunctional
    extend AppCallback::Helpers

    AppCallback.registry.add('KeyScheme::SessionKeys' => self)

    def self.call callback_request
      case callback_request[:action]
        when 'client-api/v10/configure-terminal/commit'
          return configure_terminal(callback_request)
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
      terminal = ctx[:terminal]
      # options = cb_request[:options]

      unless terminal.key(:pin)
        return decline(ctx, ResponseCode::RC_INVALID_SESSION_PIN_KEY)
      end

      pos_key = terminal.key(:pin).value

      AppCallback::Response.factory(ctx,
        status: 'approved',
        translate_pin_options: {
          incoming_key: pos_key,
          incoming_pin_format: "ISO0",
        }
      )
    end

    def self.configure_terminal cb_request
      ctx = cb_request.ctx
      request = ctx[:request]
      return false unless request[:profile].blank? or request[:profile] == 'session-keys'

      terminal = ctx[:terminal]

      unless terminal.key(:tmk)
        ctx.raise_validation_error! ResponseCode::RC_VALIDATION_ERROR, append: "TMK not defined"
        return decline(ctx, ResponseCode::RC_VALIDATION_ERROR.with(append: "TMK not defined"))
      end

      session_keys = Terminal::RefreshSessionKeys[terminal, key_format: request[:key_format]]

      ctx[:response].merge!(
        pin_key: session_keys[:pin_key_pos],     # *_pos keys are encrypted under POS' TMK
        pin_key_kcv: session_keys[:pin_key].kcv, # KCV is used to compare imported keys between host & POS
        data_key: session_keys[:data_key_pos],
        data_key_kcv: session_keys[:data_key].kcv,
        mac_key: session_keys[:mac_key_pos],
        mac_key_kcv: session_keys[:mac_key].kcv,
      )

      if InfoSwitch.env == :test
        ctx[:response].merge!(
          pin_key_host: session_keys[:pin_key].value,   # we add this for tests
          data_key_host: session_keys[:data_key].value,
          mac_key_host: session_keys[:mac_key].value,
        )
      end

      AppCallback::Response.factory(ctx, status: 'approved')
    end

  end
end
