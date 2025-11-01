module ApiAuthorization::Authenticator
  class InfoSwitchDukptHcmacDesSha512
    include Functional
    include ValidationRaisable

    BDK = InfoSwitch.get_env "DUKPT_HCMAC_DES_SHA512_BDK", "bdk_test"

    def initialize options = {}
      @dukpt_method = 'dukpt'
      if options[:dukptd]
        @dukpt_method = 'dukptd'
      end
    end

    def call resolver_rv, message, req_digest
      result = nil
      terminal = resolver_rv[:terminal] || validation_error("resolver should have returned a terminal object")
      req_digest || validation_error("req_digest is missing")

      _, ksn, hcmac = req_digest.split(/^(.*?):/)
      ksn   || validation_error("KSN missing from digest")
      hcmac || validation_error("hcmac missing from digest")
      key_spec = "#{BDK}##{@dukpt_method}_#{ksn}"

      begin
        crypto = Gateway::Crypto.new
        hcmac_ok = crypto.hcmac_verify(hcmac, message, key: key_spec)

      rescue ValidationRaisable::ValidationError, Gateway::Crypto::ArgumentError => e
        result = "#{e.class}: #{e.message}"

      rescue Gateway::Crypto::ServerError => e
        # hcmac is not good
      end

      if InfoSwitch.development_system?
        calculated_digest = "#{ksn}:#{crypto.hcmac_generate(message, key: key_spec)}"
      end

      result ||= 'Digest is wrong' unless hcmac_ok

      result ||= 'approved'

      {
        clear: message,
        digest: calculated_digest,
        result: result
      }
    end


  end
end
