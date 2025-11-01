module AppCallback::KeyScheme
  class AcquirerManaged
    # NOTE: always keep callbacks ClassFunctional => and if necessary do an explicit new.action(ctx)
    # if some action needs to be executed that requires an internal state - or extract complex logic
    # into a functional class
    extend ClassFunctional
    extend AppCallback::Helpers

    # TODO:
    #   1. support in this module for multiple TACQ logids
    #   2. support for regexp matchers?
    #   3. how to assert configure-terminal?
    #   4. ??

    AppCallback.registry.add('KeyScheme::AcquirerManaged' => self)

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
      exp_tacq_logid = cb_request[:args][0]
      return false unless ctx.tacq&.logid == exp_tacq_logid

      request = ctx[:request]
      AppCallback::Response.factory(ctx,
        status: 'approved',
        translate_pin_rv: {
          pin_block: request[:pin_block]
        }
      )
    end

    def self.configure_terminal cb_request
      ctx = cb_request.ctx
      request = ctx[:request]
      terminal = ctx[:terminal]

      return false unless request[:profile] =~ /^tacq\//
      tacq_logid = request[:profile].gsub(/^tacq\//, '')

      tacq = terminal.get_tacq_for_logid(tacq_logid.to_s)
      return false unless tacq

      gw = tacq.gateway_factory(ctx)

      ctx = gw.commit

      if ctx.acq_response.response_code.status == 'approved'
        ctx[:response].merge!(ctx.acq_response[:session_keys])

      else
        return decline(ctx.acq_response.response_code)
      end

      AppCallback::Response.factory(ctx, status: 'approved')
    end

  end
end
