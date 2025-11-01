module ApiEncryption::Crypto
  class TerminalSessionDataZlib
    include ValidationRaisable

    def self.encrypt json_api, authorizer_rv, clear, options = {}
      TerminalSessionData.encrypt(json_api, authorizer_rv, apply(clear){|obj| Zlib::Deflate.deflate(obj)}, options)
    rescue Zlib::DataError => e
      validation_error("invalid zlib payload: #{e.message}")
    end

    def self.decrypt json_api, authorizer_rv, encrypted, options = {}
      apply(TerminalSessionData.decrypt(json_api, authorizer_rv, encrypted, options)) do |obj|
        Zlib::Inflate.inflate(obj)
      end
    rescue Zlib::DataError => e
      validation_error("invalid zlib payload: #{e.message}")
    end


    private

    # See RouteHelper#encrypt_roda_response
    def self.apply obj
      if obj.is_a?(String)
        yield(obj)
      elsif obj.is_a?(Array)
        return obj.map{|el| yield(el)}
      else
        validation_error("argument #{obj} is invalid")
      end
    end

  end
end
