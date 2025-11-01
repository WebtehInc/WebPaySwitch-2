module AppCallback
  class RunAll
    extend ClassFunctional

    class InvalidCallback < StandardError; end

    def self.call ctx, options = {}
      action = options.delete(:action) || ctx[:action]
      raise ArgumentError.new("expected ctx to quack like a hash, got #{ctx.class}") unless ctx.respond_to?(:[])
      raise ArgumentError.new("expected a ctx[:action] or options[:action]") unless action
      raise ArgumentError.new("expected a ctx[:terminal]") unless ctx[:terminal]
      raise ArgumentError.new("expected a terminal with client_application_version") unless ctx[:terminal].client_application_version

      callback_action = [action, options.delete(:callback)].compact.join('/')

      before_action = ctx[:action] # USED ONLY IN SANITY CHECKS

      cav = ctx[:terminal].client_application_version
      merchant = ctx[:terminal].merchant
      ctx[:env][:app_callbacks] ||= []
      (GlobalCallbacks.get_callbacks + cav.callbacks + merchant.callbacks).each do |callback_w_args|
        callback_w_args = [callback_w_args] unless callback_w_args.is_a?(Array)
        callback = callback_w_args[0]
        callback_args = callback_w_args[1..-1]

        callback_function = AppCallback.registry.resolve(callback)
        callback_request  = AppCallback::Request.factory(ctx, action: callback_action, args: callback_args, options: options.freeze)
        callback_rv = callback_function[callback_request]
        next unless callback_rv # nothing to see here, carry on

        callback_ctx = callback_rv.ctx
        if !callback_ctx.respond_to?(:[]) || callback_ctx[:action] != before_action
          InfoSwitch.log.error(
            error: 'invalid callback rv',
            ctx: ctx,
            callback:    callback_w_args,
            callback_rv: callback_rv
          )
          raise InvalidCallback.new("#{callback_w_args} returned a non-context #{callback_rv.class} #{callback_rv.inspect}")
        end

        ctx[:env][:app_callbacks] << {
          callback: callback,
          request: callback_request,
          response: callback_rv
        }
        ctx = callback_ctx
      end

      ctx
    end
  end
end
