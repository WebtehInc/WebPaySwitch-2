class FileStreamer
  class ErrorHandler
    extend ClassFunctional

    def self.call roda, options = {}
      response = roda.response

      terminal_id = options.delete(:terminal_id)
      merchant_id = options.delete(:merchant_id)

      yield

    rescue ValidationRaisable::ValidationError => e
      code, message = e.message.split("/")
      code = code.to_i

      Event.exception(e, merchant_id: merchant_id, terminal_id: terminal_id) if code >= 400

      response.status = code
      response.finish
      "#{code}: #{message}"

    rescue Exception => e
      Event.exception(e)
      response.status = 500
      response.finish
      "Internal Server Error"
    end
  end
end
