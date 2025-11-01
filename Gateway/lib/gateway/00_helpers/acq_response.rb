module Gateway::Helpers
  class AcqResponse < AcqRequest
    attribute :acq_response_code
    attribute :acq_response_message

    attribute :voice_referral_phone_no

    attribute :response_code

    attribute :exchange_margin
    attribute :exchange_rate

    attribute :dcc_provider

    attribute :input_timeout
    attribute :fadeout_timeout

    attribute :qr_text

    attribute :funding_pan
    attribute :funding_expiration_date

    attribute :authorized_amount

    def status
      response_code.try(:status)
    end

    def response_message
      response_code.try(:response_message)
    end
  end
end
