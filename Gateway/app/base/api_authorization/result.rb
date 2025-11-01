module ApiAuthorization
  class Result < Hash

    def ok?
      !has_key?(:error)
    end

    def error
      self[:error]
    end

    def response
      rv = self.slice(:status, :error)

      if ::InfoSwitch.development_system?
        rv.merge!(
          digest_hint: self[:clear_for_digest],
          calculated_digest: self[:calculated_digest]
        )
      end

      rv
    end

    def calculated_digest
      self[:calculated_digest]
    end

  end
end
