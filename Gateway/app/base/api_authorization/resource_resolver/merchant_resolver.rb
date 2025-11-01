module ApiAuthorization
  class MerchantResolver
    include Functional
    include ValidationRaisable

    def call authenticity_token
      merchant = Merchant.find_by_authenticity_token authenticity_token
      validation_error 'Merchant not found' unless merchant
      {
        secret: merchant.api_secret,
        merchant: merchant
      }
    end
  end
end
