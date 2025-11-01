module AppCallback::InitializeTerminal
  class HsmGeneratesTmk

    # NOTE: always keep callbacks ClassFunctional => and if necessary do an explicit new.action(ctx)
    # if some action needs to be executed that requires an internal state - or extract complex logic
    # into a functional class
    extend ClassFunctional
    extend AppCallback::Helpers
    include ValidationRaisable

    AppCallback.registry.add('InitializeTerminal::HsmGeneratesTmk' => self)

    def self.call callback_request
      case callback_request[:action]
        when 'client-api/v10/initialize-tmk/commit'
          return initialize_tmk(callback_request)
        else
          return false
      end
    end


    # =======================================================================
    #                          CALLBACKS
    # =======================================================================

    def self.initialize_tmk cb_request
      ctx = cb_request.ctx
      request = ctx[:request]
      t = ctx.terminal
      return false unless request[:profile].blank? or request[:profile] == 'session-keys'

      if t.key(:tmk)&.value.to_s.length > 1
        validation_error('terminal already has a TMK set up, remove it first')
      end

      mode = request[:mode] || validation_error('mode argument missing')

      if mode == 'rsa'
        rsa_public_key = request[:rsa_public_key]

      elsif mode == '3des'
        des_key = request[:des_key]

      else
        validation_error("unsupported mode argument: #{mode}")

      end

      generate_tmk_rv = t.generate_tmk(their_key: des_key, rsa_public_key: rsa_public_key)

      rv = {
        status: 'approved',
        key: generate_tmk_rv[:tmk_key_pos],
        kcv: generate_tmk_rv[:tmk_key_kcv],
      }

      ctx.response = rv

      AppCallback::Response.factory(ctx, status: 'approved')
    end


  end
end
