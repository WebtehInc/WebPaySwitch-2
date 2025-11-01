module ApiHelper
  class Wrapper
    extend ClassFunctional

    def self.call(api, request, options = {})
      nolog = options.delete(:nolog)

      ctx = ApiHelper::Context.new

      raise ArgumentError.new("api must be a Class, it is #{api}") unless api.is_a?(Class)
      raise ArgumentError.new("api must not be The Class (ie AuthorizeOrPurchase, not +Class+), it is #{api}") if api == Class

      ctx[:action] = api.to_s.underscore.dasherize

      ctx.request = request

      yield(ctx)

    rescue ValidationRaisable::ValidationError => e
      Event.exception(e, event_attributes(ctx).merge(severity: 'warn'))

      resp = {
        status: 'declined',
        message: e.message
      }

      http_code = 406
      http_code = 200 if options.delete(:ignore_validation_error)
      ctx.merge!(
        http_code: http_code,
        response: resp,
        exception: e
      )

    rescue Exception => e
      Event.exception(e, event_attributes(ctx))

      resp = {
        status: 'error',
        message: "#{e.class}: #{e.message}"
      }

      ctx.merge!(
        http_code: 500,
        response: resp,
        exception: e
      )

    ensure
      unless nolog
        InfoSwitch.log.debug(ctx.slice(:api, :request, :response, :env, :exception).dup_and_deblankify)
      end
    end


    private

    def self.event_attributes(ctx)
      ctx.slice(:terminal_id, :merchant_id, :transaction_id, :reference_class, :reference_id)
    end


  end
end
