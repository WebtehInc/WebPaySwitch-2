module ClientApi::V10

  class TransactionStore < Struct.new(:ctx)

    # configuration attributes
    attr_accessor :ie, :template, :direction, :dcc_t

    # local use variables
    attr_accessor :t


    # ======================== BEGIN: delegates =========================
    # context
    delegate :request, :acq_request, :acq_response,
      :transaction_type, :terminal, :tacq, :acquirer, :merchant, :locally_originated,
      to: :ctx

    # merchant
    delegate :id,
      to: :merchant, prefix: true, allow_nil: true

    # terminal
    delegate :id, :tid, :mid, :batch_id,
      to: :terminal, prefix: true, allow_nil: true

    # terminal acq account
    delegate :id, :tid, :mid, :batch_id, :dcc_provider,
      to: :tacq, prefix: true, allow_nil: true

    # acquirer
    delegate :id, :gateway, :batch_id, :business_date,
      to: :acquirer, prefix: true, allow_nil: true
    # ======================== END:   delegates =========================

    def self.get_next_RRN
      DB.fetch("select nextval('transaction_reference_number_seq')").first[:nextval]
    end

    def store_saf_transaction direction, options = {}
      @template = options[:template]
      return store_transaction(direction, options) unless template
      return store_transaction(direction, options) unless locally_originated

      last_auto_reversal = template.history.last_auto_reversal_response
      return store_transaction(direction, options) unless last_auto_reversal

      @t = last_auto_reversal
      if direction == :request
        t.raw_messages_dataset.delete
      else
        t.saf_history << {
          created_at: t.with_client_tz(t.created_at),

          reference_number: t.reference_number,
          systan: t.systan,
          acq_systan: t.acq_systan,
          acq_reference_number: t.acq_reference_number,

          response_message: t.response_message,
          response_code: t.response_code,
          acq_response_message: t.acq_response_message,
          acq_response_code: t.acq_response_code,
        }
        store_acq_response_attributes
      end

      # make sure custom attributes are persisted
      t.persist_custom_data!

      generate_rrn_and_save!
      ctx.assign_unassigned_events!

      t
    end

    def store_transaction direction, options = {}
      @ie = options.delete(:ignore_errors)
      @template = options.delete(:template)
      @dcc_t = options.delete(:dcc_t)
      @direction = direction
      @response_code = options.delete(:response_code)

      @t = transaction_factory(direction, template: template)
      store_fresh_transaction_attributes if !template
      store_dcc_request_attributes if dcc_t
      store_basic_transaction_attributes

      store_cardholder_attributes if cardholder_data_entry?

      if direction == :response
        set_batch_ids_again
        store_acq_response_attributes
        store_dcc_response_attributes if successful_dcc_response?
      else
        store_request_attributes
        store_reversal_request_attributes if reversal?
      end

      # make sure acq_amount reflects the reality of DCC
      t.acq_amount = ( t.amount * (t.dcc_multiplier&.to_d || t.currency_exchange_rate || 1) ).round if direction == :request && t.amount
      t.acq_amount = ( acq_response.authorized_amount * (t.dcc_multiplier&.to_d || t.currency_exchange_rate || 1) ).round if direction == :response && acq_response.authorized_amount.present?

      # make sure custom attributes are persisted
      t.persist_custom_data!

      # set what is remaining in options
      t.set(options)

      generate_rrn_and_save!
      ctx.assign_unassigned_events!

      t
    end

    def store_acq_request_attributes t, acq_request
      @t = t
      return unless t

      t_set(
        acq_request_custom_attributes: acq_request.custom_attributes,
        acq_transaction_type: acq_request.transaction_type,
      )
      t.acq_reference_number = acq_request.reference_number if acq_request.reference_number
      t.persist_custom_data!
      t.save_changes
    end


    private

    # amount & currency are, atypically, absent in reversal messages
    def store_reversal_request_attributes
      t_set(
        reversal_reason: request[:reversal_reason]
      )

      return unless template
      t_set(
        amount: template.amount,
        currency: template.currency
      )
    end

    def store_acq_response_attributes
      acq_response.custom = {} unless acq_response.custom.is_a? Hash

      t_set(acq_response_custom_attributes: acq_response.custom_attributes)
      t_set(response_custom_attributes: template.custom_attributes[:response_custom_attributes].merge(acq_response.custom))

      rc = @response_code || acq_response.response_code
      unless rc
        rc = ResponseCode::RC_UNKNOWN_ERROR
        ctx.log_and_go{ raise("unhandled response code") }
      end

      t_set(
        approval_code: acq_response.approval_code,
        reference_number: template.try(:reference_number),
        response_code: rc.response_code,
        response_message: rc.response_message,
        status: rc.status,
        acq_systan: string_to_i(acq_response.systan),
        acq_reference_number: acq_response.reference_number,
        acq_response_code: acq_response.acq_response_code,
        acq_response_message: acq_response.acq_response_message,
        qr_text: acq_response.qr_text,
        acq_response_custom_attributes: acq_response.custom_attributes,
      )

      # underpaid scenario
      if acq_response.authorized_amount.present?
        t_set(
          amount: acq_response.authorized_amount
        )
      end
    end

    def store_dcc_response_attributes
      t_set(
        dcc_performed: true,
        currency_exchange_rate: acq_response.exchange_rate,
        currency_exchange_margin: acq_response.exchange_margin,
        dcc_multiplier: acq_response.acq_amount.to_d / request[:amount].to_d,
        acq_amount:   acq_response.acq_amount,
        acq_currency: acq_response.acq_currency
      )
    end

    def store_request_attributes
      t_set(
        amount:   request[:amount],
        currency: request[:currency],
        client_created_at: to_date(request[:created_at]),
        systan:   request[:systan],

        offline: request[:offline],
        voice_referral_rrn: request[:voice_referral_rrn],
        psd2_initiating_trx_rrn: request[:psd2_initiating_trx_rrn],
        notify_url: request[:notify_url]
      )

      if ecommerce?
        t_set(
          eci: request[:eci],
          xid: request[:xid],
          cavv: request[:cavv],
          ds_xid:  request[:ds_xid],
          sca_exemption: request[:sca_exemption],
          veres_status: request[:veres_status],
          pares_status: request[:pares_status],
          ch_full_name: request[:ch_full_name],
          ch_address: request[:ch_address],
          ch_phone: request[:ch_phone],
          ch_city: request[:ch_city],
          ch_ip: request[:ch_ip],
          ch_country: request[:ch_country]
        )
      end

      if request[:custom].present?
        request_custom_attributes = ( t.custom_attributes.request_custom_attributes || {} ).merge(request[:custom])
        t_set(request_custom_attributes: request_custom_attributes)
      end

      t_set(approval_code: request[:approval_code]) if request[:offline]
    end

    def set_batch_ids_again
      t_set(
        batch_id: terminal_batch_id,
        tacq_batch_id: tacq_batch_id,
        acq_batch_id: acquirer_batch_id,
        business_date: acquirer_business_date,
      )
    end

    def store_basic_transaction_attributes
      t_set(
        direction: direction,

        batch_id: terminal_batch_id,
        tacq_batch_id: tacq_batch_id,
        acq_batch_id: acquirer_batch_id,
        business_date: acquirer_business_date,

        transaction_type: transaction_type,
        acq_transaction_type: acq_request.transaction_type,

        transmission_time: ctx[:trx_started_at],
        time_spent: Time.now - ctx[:trx_started_at]
      )
    end

    def store_fresh_transaction_attributes
      t_set(
        client_application_version_id: terminal&.client_application_version&.id,
        terminal_id: terminal_id,
        terminal_acquiring_account_id: tacq_id,
        acquirer_id: acquirer_id,
        merchant_id: merchant_id,

        tid: terminal_tid,
        mid: terminal_mid,
        acq_tid: tacq_tid,
        acq_mid: tacq_mid,

        acq_amount:   request[:amount],
        acq_currency: request[:currency],

        installments: request[:number_of_installments],
        grace_period: request[:grace_period]
      )

      if acq_response.transaction_type == 'dcc'
        t.gateway = tacq_dcc_provider
      else
        t.gateway = acquirer_gateway
      end
    end

    def cardholder_data_entry?
      ( direction == :request && transaction_type == 'dcc' ) ||                   # transaction-dcc requests, not responses
        ['authorize', 'purchase'].include?(transaction_type) ||                       # every authorization & purchase, both direction
        credit_transaction_with_card_data?
    end

    def credit_transaction_with_card_data?
      ( request[:pan] && ['credit', 'refund', 'void'].include?(transaction_type) )  # refund with CH data, both directions
    end

    def successful_dcc_response?
      direction == :response &&
        acq_response.present? && acq_response.transaction_type == 'dcc' && acq_response.status == 'approved'
    end

    def dcc_request?
      # direction == :request && transaction_type == 'dcc' || error
      !( t.amount && t.currency_exchange_rate )
    end

    def wipe_cardholder_attributes
      t_set(
        encrypted_pan: nil,
        encrypted_emv_data: nil,
        db_key_label: nil,

        card_data_entry: nil,
        cardholder_authentication: nil,
        expiration_date: nil,
        cc_brand: nil,
        cc_issuer: nil,
      )
    end

    TRANSACTION_COLUMNS = Transaction.columns.map(&:to_s)
    CUSTOM_ATTRIBUTES_ATTRIBUTES = Transaction::CustomAttributes.attributes.map(&:to_s)

    def t_set(attributes)
      attrs_for_columns = attributes.filter{|k, v| TRANSACTION_COLUMNS.include?(k.to_s)}
      t.set(attrs_for_columns)

      attrs_for_custom_attributes = attributes.
        filter{|k, v| CUSTOM_ATTRIBUTES_ATTRIBUTES.include?(k.to_s)}.
        filter{|k, v| v.present?}
      t.custom_attributes_set(attrs_for_custom_attributes)

      t
    end

    def store_cardholder_attributes
      wipe_cardholder_attributes if direction == :request && credit_transaction_with_card_data?

      pan = request[:pan]
      acq_response.custom = {} unless acq_response.custom.is_a? Hash
      funding_pan = acq_response[:funding_pan] if acq_response.present? && acq_response[:funding_pan].present?
      funding_expiration_date = acq_response[:funding_expiration_date] if acq_response.present? && acq_response[:funding_expiration_date].present?
      emv = direction == :request ? request[:emv_data] : acq_response.emv_data

      t_set(
        pos_entry_mode: request[:pos_entry_mode] || acq_request.pos_entry_mode,
        service_code: extract_service_code(request[:track2]),

        card_data_entry: request[:card_data_entry],
        cardholder_authentication: request[:cardholder_authentication],
        expiration_date: request[:expiration_date],
      )

      if funding_expiration_date.present?
        t_set(
          funding_expiration_date: funding_expiration_date
        )
      end

      t_set(
        cc_brand: ctx.cc_helper.resolve_card_type[:brand],
        cc_issuer: ctx.cc_helper.resolve_card_type[:issuer],
      )

      t.set_encrypted_sensitive_data(
        pan: pan, emv_data: emv || {}, funding_pan: funding_pan
      )
    end

    def store_dcc_request_attributes
      t_set(
        dcc_performed: @dcc_t.dcc_performed,
        currency_exchange_margin: @dcc_t.currency_exchange_margin,
        currency_exchange_rate:   @dcc_t.currency_exchange_rate,
        dcc_multiplier: @dcc_t.dcc_multiplier,
        acq_amount:   @dcc_t.acq_amount,
        acq_currency: @dcc_t.acq_currency,
        reference_number: @dcc_t.reference_number
      )
    end

    def reversal?
      transaction_type =~ /_reversal/
    end

    def generate_rrn_and_save!
      if !template
        t.reference_number ||= next_rrn
      end
      t.save_changes
    end

    def ignore_errors(bool)
      yield
    rescue Exception => e
      raise e unless bool
      nil
    end

    def crypto
      @crypto ||= Gateway::Crypto.new
    end

    def to_date date
      if date.is_a? String
        DateTime.parse date
      else # date is a Date
        date
      end
    end

    def string_to_i string
      if [ string.to_i.to_s, '' ].include?(string.to_s.gsub(/^0+/, ''))
        string.to_i
      else
        -1
      end
    end

    def extract_service_code track2
      Gateway::Helpers::Track2.new(track2).service_code
    end

    def next_rrn
      @next_rrn ||= self.class.get_next_RRN
    end

    def ecommerce?
      request[:card_data_entry] == 'e-commerce' || request[:card_data_entry] == 'moto'
    end

    def transaction_factory direction, options = {}
      template = options.delete(:template)
      return Transaction.new unless template

      response_after_request = template.direction.to_s == 'request' && direction.to_s == 'response'

      if response_after_request
        rv = template
      else
        rv = Transaction.new(template.values.except(
          :id, :created_at, :updated_at,
          :approval_code, :response_code, :response_message, :status, :acq_systan, :acq_response_code, :acq_response_message
        ))
      end

      rv
    end

  end

end
