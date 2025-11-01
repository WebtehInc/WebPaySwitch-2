module ApiAuthorization::Authenticator
  class InfoSwitchHmacSha512Fixed
    extend ClassFunctional
    include ValidationRaisable

    def self.call resolver_rv, message, req_digest
      result = "approved"
      secret = resolver_rv[:secret] || validation_error("resolver returned an invalid response: secret missing")
      secret.to_s.length > 6 || validation_error("resolver returned a short secret, did you mean to use a different authenticator?")

      clear_for_digest = "#{secret}\n#{message}"
      calculated_digest = Digest::SHA512.hexdigest clear_for_digest
      result = 'Digest is wrong' if calculated_digest != req_digest.to_s.downcase

      {
        clear: clear_for_digest,
        digest: calculated_digest,
        result: result
      }
    end


  end
end
