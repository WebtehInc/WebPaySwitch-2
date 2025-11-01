module AppCallback::TransactionNotifier
  class HttpNotifier
    # NOTE: always keep callbacks ClassFunctional => and if necessary do an explicit new.action(ctx)
    # if some action needs to be executed that requires an internal state - or extract complex logic
    # into a functional class
    extend ClassFunctional
    extend AppCallback::Helpers

    AppCallback.registry.add('TransactionNotifier::HttpNotifier' => self)

    def self.call callback_request
      verify_arguments callback_request[:args]

      case callback_request[:action]
        when Regexp.new('client-api/v10/.*/ensure')
          return notify_endpoint(callback_request)
        else
          return false
      end
    end

    # =======================================================================
    #                          CALLBACKS
    # =======================================================================

    private

    def self.notify_endpoint cb_request
      ctx = cb_request.ctx
      return unless ctx.trx.present?

      url = cb_request[:args][0]

      Transaction::FaradayNotifierJob.perform_async(ctx.trx.id, url: url)
      AppCallback::Response.factory(ctx, status: 'approved')
    end

    def self.verify_arguments args
      raise ArgumentError.new 'Argument for HttpNotifier must be provided' if args.empty?
      raise ArgumentError.new 'Provided too many arguments for HttpNotifier' if args.size > 1
      raise ArgumentError.new 'Argument is not a valid URI string' if !(args[0] =~ URI::regexp)
    end
  end
end
