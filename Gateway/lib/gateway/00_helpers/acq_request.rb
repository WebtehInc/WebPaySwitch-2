module Gateway::Helpers
  class AcqRequest < HashContainer
    attribute :created_at

    attribute :amount
    attribute :currency

    attribute :acq_amount
    attribute :acq_currency

    attribute :emv_data, default: -> { Gateway::Helpers::EmvData.new }
    attribute :expiration_date
    attribute :pan
    attribute :pin_block
    attribute :pin_block_format
    attribute :cvv
    attribute :reference_number
    attribute :systan
    attribute :track2
    attribute :transaction_type
    attribute :installments
    attribute :grace_period
    attribute :retry

    attribute :pos_entry_mode
    attribute :card_data_entry
    attribute :cardholder_authentication

    attribute :offline
    attribute :approval_code

    attribute :original_transaction
    attribute :dcc_transaction

    attribute :voice_referral_rrn

    attribute :psd2_initiating_trx_rrn

    # e-commerce attributes
    # attribute :eci
    # attribute :xid
    # attribute :cavv
    # attribute :veres_status
    # attribute :pares_status
    # attribute :ch_full_name
    # attribute :ch_address
    # attribute :ch_phone
    # attribute :ch_city
    # attribute :ch_ip
    # attribute :ch_country
    attribute :ipg_data, default: -> { SafeHash.new }

    attribute :custom, default: -> { Hash.new }  # from request, a bit confusing
    attribute :custom_attributes, default: -> { Hash.new }

    attribute :trx_uuid

    def contactless?
      card_data_entry =~ /_cless/
    end
  end
end
