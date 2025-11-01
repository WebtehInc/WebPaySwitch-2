module ApiAuthorization
  class DummyResolver < Struct.new(:exp_authenticity_token, :exp_secret)
    include ValidationRaisable

    def call authenticity_token
      validation_error 'Authenticity token is wrong' unless exp_authenticity_token == authenticity_token
      {
        secret: exp_secret
      }
    end
  end
end
