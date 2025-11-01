module ClientApi::V10
  class ClientApi::V10::PrepareTransaction < ClientApi::V10::Base

    # ClientApi::V10::PrepareTransaction[ClientApi::V10::PrepareTransaction.mock_object]

    attr_accessor :ctx_dcc

    include ClientApi::V10::TransactionHelpers

    class Request < ClientApi::V10::Base::Request
      # Not sensitive:
      attribute? :amount,          Types::Coercible::Integer
      attribute? :currency,        Types::Coercible::Integer
      attribute? :systan, Types::Coercible::Integer
      attribute? :transaction_type, Types::String
      attribute? :exp_transaction_type, Types::String
      attribute? :created_at, Types::DateTime

      attribute? :dcc, Types::Bool
      attribute? :number_of_installments, Types::String

      # Card-related attributes
      include ClientApi::V10::TransactionHelpers::CardAttributes
    end

    def self.mock_purchase_object attrs = {}
      mock_object({exp_transaction_type: 'purchase'}.merge(attrs))
    end

    def self.mock_object attrs = {}
      terminal = attrs.delete(:terminal)
      authenticity_token = attrs.delete(:authenticity_token) || terminal.try(:authenticity_token) || Terminal::TEST_AUTHENTICITY_TOKEN
      terminal = Terminal.find_by_authenticity_token(authenticity_token)
      card_logid = attrs.delete(:card_logid) || :default
      card = IssuedCard.find_by_logid(card_logid)
      test_case = attrs.delete(:case)
      full_sensitive_card_data = attrs.delete(:full_sensitive_card_data)

      mock = {
        authenticity_token: authenticity_token,
        terminal: terminal,
        application_version: '1.0 Blue Penguin',
        transaction_type: 'prepare',
        exp_transaction_type: 'authorize',
        pan: card.pan,
        track2: card.track2,
        amount: 10001,  # 10000 if you want a decline
        currency: '191', # merchant wants to make a HRK transaction, the card wants something else
        created_at: Time.now,
        systan: rand(10**6),
        expiration_date: card.expiration_date,
        pos_entry_mode: '051',
        random: SecureRandom.base64,
        card_data_entry: 'emv',
        cardholder_authentication: 'offline pin',
        dcc: true,
        custom: { "foo" => 'bar' }
      }.merge(attrs)

      if test_case
        mock[:card_data_entry], mock[:cardholder_authentication] = test_case.split(/ *(.*)\/ *(.*)/).last(2)
      end

      if full_sensitive_card_data
        mock.merge!(IssuedCard.find_by_logid(card_logid).attributes_for_transaction(mock, attrs))
      end

      mock
    end

    def prepare
      super

      ctx.acq_request = Gateway::Helpers::AcqRequest.new(
        transaction_type: 'prepare',
        acquirer: acquirer_logid,
        tacq: tacq_logid,
        tid: tacq_tid,
        mid: tacq_mid,
        amount: request[:amount],
        currency: request[:currency],
        systan: request[:systan],
        created_at: created_at,

        pan: request[:pan],
        cvv: request[:cvv],
        pin_block: request[:pin_block],
        pin_block_format: request[:pin_block_format],
        expiration_date: request[:expiration_date],
        track2: request[:track2],
        emv_data: request[:emv_data].try(:dup).try(:freeze) || Gateway::Helpers::EmvData.new,
        installments: request[:number_of_installments],

        pos_entry_mode: request[:pos_entry_mode],
        card_data_entry: request[:card_data_entry],
        cardholder_authentication: request[:cardholder_authentication],

        custom: request[:custom] || {}
      )

      @installments_options = build_installment_options
      if @installments_options[:error]
        @installments_options[:error] = @installments_options[:error].response_message
      end

      validation_error!(ResponseCode::RC_VALIDATION_ERROR, append: 'systan') unless systan.to_i > 0
      validation_error!(ResponseCode::RC_UNSUPPORTED_TRANSACTION_TYPE, append: "#{transaction_type}") unless transaction_type == 'prepare'
      validation_error!(ResponseCode::RC_UNSUPPORTED_EXPECTED_TRANSACTION_TYPE, append: "#{request[:exp_transaction_type]}") unless request[:exp_transaction_type] == 'authorize' || request[:exp_transaction_type] == 'purchase'
      validation_error!(ResponseCode::RC_DUPLICATE_TRANSACTION) if Transaction.where(terminal_id: terminal_id, batch_id: terminal_batch_id, systan: systan).where{ created_at > Time.now - Transaction::SYSTAN_TIMEOUT }.count > 1
      validation_error!(ResponseCode::RC_VALIDATION_ERROR, append: 'PAN') if !ctx.cc_helper.try(:valid?) # if trx.card_data_entry == 'keyed' && !ctx.cc_helper.try(:valid?)

      gw_prepare! unless validation_error
    end

    def commit
      super

      @ctx_dcc = nested_ctxs[:dcc] = DynamicCurrencyConversion[request] if dcc_requested? && ['off-us', 'xml-sim'].include?(ctx.cc_helper.issuer)
      gw_commit!

      ctx.response = build_api_response
    end

    def on_error e = nil
      super e

      ctx.response = build_api_response error: error_message(e)
    end

    def rollback e
      super
      gw_rollback!
    end


    private

    def build_api_response options = {}
      error = options.delete(:error)
      dcc_response = ctx_dcc.try(:response)
      custom_response = acq_response.custom

      rv = {
        acquirer: acquirer_logid,
        tacq: tacq_logid,
        mid: tacq_mid,
        tid: tacq_tid,
        authenticity_token: request[:authenticity_token],
        systan: request[:systan],
      }

      if custom_response
        rv.merge!(custom: custom_response)
      end

      if dcc_response
        rv.merge!(dcc: dcc_response)
      end

      rv.merge!(installments: @installments_options)

      if error
        rv.merge!( error: error )
      end

      rv
    end

    def dcc_requested?
      request[:dcc] && ctx.dcc_gw
    end

  end

end
