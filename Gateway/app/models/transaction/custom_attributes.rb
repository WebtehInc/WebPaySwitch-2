class Transaction
  class CustomAttributes < HashContainer

    def self.overlapping_with_columns
      @overlapping_with_columns ||= (Transaction.columns & attributes).sort
    end

    # https://github.com/info-sig/InfoSwitch/issues/254 TO REMOVE FROM CUSTOM ATTRIBUTES
    attribute :card_data_entry
    attribute :cardholder_authentication
    #-------------------

    # https://github.com/info-sig/InfoSwitch/issues/254 TO REMOVE FROM COLUMNS:
    attribute :offline
    attribute :installments
    attribute :grace_period
    attribute :dcc_performed
    attribute :currency_exchange_margin
    attribute :currency_exchange_rate
    attribute :dcc_multiplier
    attribute :db_key_label  # note to future me: you'll have to edit Transaction#set_encrypted_sensitive_data when you remove this guy
    #-------------------

    attribute :reversal_reason
    attribute :voice_referral_rrn

    attribute :encrypted_pan
    attribute :encrypted_emv_data

    attribute :encrypted_funding_pan
    attribute :funding_expiration_date

    attribute :pos_entry_mode
    attribute :service_code

    # e-commerce attributes
    attribute :eci
    attribute :xid
    attribute :cavv
    attribute :ds_xid
    attribute :sca_exemption
    attribute :veres_status
    attribute :pares_status
    attribute :ch_full_name
    attribute :ch_address
    attribute :ch_phone
    attribute :ch_city
    attribute :ch_ip
    attribute :ch_country

    attribute :data, default: -> { {} }

    attribute :request_custom_attributes, default: -> { {} }
    attribute :acq_request_custom_attributes,   default: -> { {} }
    attribute :acq_response_custom_attributes,  default: -> { {} }
    attribute :response_custom_attributes, default: -> { {} }
    attribute :saf_history, default: -> { [] }

    attribute :qr_text
    attribute :trx_uuid
    attribute :notify_url
  end
end
