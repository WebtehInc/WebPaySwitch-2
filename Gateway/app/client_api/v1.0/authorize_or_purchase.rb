module ClientApi::V10
  # functional programming, this class has only one job, to process POST requests to
  # /cliennt_api/v10/authorize_or_purchase
  class AuthorizeOrPurchase < ClientApi::V10::Base
    include Functional

    # ClientApi::V10::AuthorizeOrPurchase.call(ClientApi::V10::AuthorizeOrPurchase.mock_object)

    include ClientApi::V10::TransactionHelpers

    # EMV specification defines communication between POS terminals and payment providers, see https://www.emvco.com/
    # These constants are used for validation

    # See definitions: Gateway::Helpers::EmvData.tag_definitions.slice(ClientApi::V10::AuthorizeOrPurchase::NECESSARY_EMV_REQUEST_FIELDS)
    # see Gateway/config/emv_tags.yml
    NECESSARY_EMV_REQUEST_FIELDS = [ '5F34', '95', '9A', '9C', '9F02', '9F03', '9F08', '9F09', '9F10', '9F1E', '9F26', '9F27', '9F33', '9F34', '9F36', '9F37', '9F1A', '5F2A', '9F35', '84', '9F41', '82']
    # See definitions: Gateway::Helpers::EmvData.tag_definitions.slice(ClientApi::V10::AuthorizeOrPurchase::NECESSARY_EMV_CONTACTLESS_FIELDS)
    NECESSARY_EMV_CONTACTLESS_FIELDS = [ '9F6E', '9F66', '9F7C' ]
    # See definitions: Gateway::Helpers::EmvData.tag_definitions.slice(ClientApi::V10::AuthorizeOrPurchase::NECESSARY_EMV_RESPONSE_FIELDS)
    NECESSARY_EMV_RESPONSE_FIELDS = [ '8A', '91', '72', '71' ]
    # See definitions: Gateway::Helpers::EmvData.tag_definitions.slice(ClientApi::V10::AuthorizeOrPurchase::NECESSARY_AMEX_EMV_REQUEST_FIELDS)
    NECESSARY_AMEX_EMV_REQUEST_FIELDS = ['5F28',  '5F2A',  '5F34', '82', '84', '95', '9A', '9B', '9C', '9F02', '9F03', '9F06', '9F07', '9F09', '9F10', '9F1A', '9F26', '9F27', '9F33', '9F34', '9F35', '9F36', '9F37']

    # This class represents request for payment or authorization that is coming to the API as POST request with json body
    class Request < ClientApi::V10::Base::Request
      # Not sensitive:
      attribute? :amount,          Types::Coercible::Integer
      attribute? :currency,        Types::Coercible::Integer
      attribute? :number_of_installments, Types::String
      attribute? :grace_period, Types::String
      attribute? :systan, Types::Coercible::Integer
      # transaction type is mostly "authorize" or "purchase", but it can also be "capture"
      attribute? :transaction_type, Types::String
      attribute? :created_at, Types::DateTime

      # DCC: Dynamic currency conversion (DCC) or cardholder preferred currency (CPC) is a process whereby the amount
      # of a Visa or MasterCard transaction is converted by a merchant or ATM to the currency of the payment card's
      # country of issue at the point of sale.

      # RRN: Retrieval Reference Number – Reference number for transaction. Must be exactly 12 characters.
      # Recommended format is a fixed value followed by a sequence, for example ACME00012345. The last six letters must
      # contain a numeric value.
      attribute? :dcc_rrn,                Types::Coercible::Integer
      attribute? :dcc_accepted_by_client, Types::Bool

      # Card-related attributes
      include ClientApi::V10::TransactionHelpers::CardAttributes

      # Offline transactions - An offline debit card is a type of automated payment card, similar to a traditional (online) debit card, that allows a cardholder to pay for goods and services directly from their bank account. As it is not "online," there is a delay before the incurred cost is debited from the account and it does not require a PIN for use. It is similar to writing a check.
      attribute? :offline, Types::Bool
      attribute? :voice_referral_rrn, Types::Integer
      attribute? :approval_code, Types::String

      # PSD2-SCA: Strong customer authentication (SCA) is a requirement of the EU Revised Directive on Payment Services (PSD2) on payment service providers within the European Economic Area. The requirement ensures that electronic payments are performed with multi-factor authentication, to increase the security of electronic payments.
      attribute? :psd2_initiating_trx_rrn, Types::Integer

      # FIXME: Document these fields
      # e-Commerce
      attribute? :eci, Types::String
      attribute? :xid, Types::String
      attribute? :ds_xid, Types::String
      attribute? :sca_exemption, Types::String
      attribute? :cavv, Types::String
      attribute? :veres_status, Types::String
      attribute? :pares_status, Types::String
      attribute? :ch_full_name, Types::String
      attribute? :ch_address, Types::String
      attribute? :ch_phone, Types::String
      attribute? :ch_city, Types::String
      attribute? :ch_ip, Types::String
      attribute? :ch_country, Types::String

      # Tacq = Terminal acquiring account, every POS terminal has tacq for every
      # acquirer that it is connected to
      # allow tacq override
      attribute? :tacq_logid, Types::String
    end

    # create approved_dcc_response method which will be called on try_history
    delegate :approved_dcc_response, to: :trx_history, allow_nil: true, prefix: true

    def self.mock_purchase_object attrs = {}
      mock_object({transaction_type: 'purchase'}.merge(attrs))
    end

    # create a mock request based on provided attributes, rest will be filled by defaults
    def self.mock_object attrs = {}
      terminal = attrs.delete(:terminal)
      dcc_t = attrs.delete(:dcc_t)
      dcc_t = dcc_t.trx if dcc_t.is_a?(Context)
      authenticity_token = attrs.delete(:authenticity_token) || terminal.try(:authenticity_token) || Terminal::TEST_AUTHENTICITY_TOKEN
      terminal = Terminal.find_by_authenticity_token(authenticity_token)
      card_logid = attrs.delete(:card_logid) || :default
      test_case = attrs.delete(:case)

      mock = {
        authenticity_token: authenticity_token,
        terminal: terminal,
        application_version: '1.0 Blue Penguin',
        transaction_type: 'authorize',
        amount: 10001,  # 10000 if you want a decline
        currency: '840',
        created_at: Time.now,
        systan: TestableSecureRandom.rand(10**6),
        random: SecureRandom.base64,
        cardholder_authentication: attrs.delete(:cardholder_authentication),
        card_data_entry: attrs.delete(:card_data_entry),
        custom: { "foo" => 'bar' }
      }

      if test_case
        mock[:card_data_entry], mock[:cardholder_authentication] = test_case.split(/ *(.*)\/ *(.*)/).last(2)
      end

      if dcc_t
        mock.merge!(
          amount:   dcc_t.amount,
          currency: dcc_t.currency,
          dcc_rrn:  dcc_t.reference_number,
          dcc_accepted_by_client: true,
        )
      end

      mock.merge!(IssuedCard.find_by_logid(card_logid).attributes_for_transaction(mock, attrs))
      mock[:track2] = "" if attrs[:voice_referral_rrn]
      mock.merge!(attrs)

      mock
    end

    # prepare and commit are called automatically by base.rb call method
    def prepare
      super

      if should_allow_dcc?
        ctx.trx = store_transaction :request, dcc_t: dcc_trx
      else
        ctx.trx = store_transaction :request
      end
      ctx.acq_request = Gateway::Helpers::AcqRequest.new(
        acquirer: acquirer_logid,
        tacq: tacq_logid,
        tid: tacq_tid,
        mid: tacq_mid,
        amount: trx.amount,
        currency: trx.currency,
        acq_amount: trx.acq_amount,
        acq_currency: trx.acq_currency,
        systan: trx.systan,
        created_at: created_at,

        pan: request[:pan],
        cvv: request[:cvv],
        pin_block: request[:pin_block],
        pin_block_format: request[:pin_block_format],
        expiration_date: trx.expiration_date,
        track2: request[:track2],
        emv_data: request[:emv_data].try(:dup).try(:freeze) || Gateway::Helpers::EmvData.new,
        installments: request[:number_of_installments],
        grace_period: request[:grace_period],

        pos_entry_mode: request[:pos_entry_mode],
        card_data_entry: request[:card_data_entry],
        cardholder_authentication: request[:cardholder_authentication],

        offline: request[:offline],
        voice_referral_rrn: request[:voice_referral_rrn],
        approval_code: request[:approval_code],

        psd2_initiating_trx_rrn: request[:psd2_initiating_trx_rrn],

        dcc_transaction: dcc_trx,

        custom: request[:custom].try(:dup).try(:freeze) || Hash.new,
      )

      if request[:card_data_entry] == 'e-commerce' || request[:card_data_entry] == 'moto'
        ctx.acq_request.ipg_data = SafeHash.new(
          eci:  request[:eci],
          xid:  request[:xid],
          cavv: request[:cavv],
          ds_xid:  request[:ds_xid],
          sca_exemption: request[:sca_exemption],

          veres_status: request[:veres_status],
          pares_status: request[:pares_status],

          ch_full_name: request[:ch_full_name],
          ch_address: request[:ch_address],
          ch_phone:   request[:ch_phone],
          ch_city:    request[:ch_city],
          ch_ip:      request[:ch_ip],
          ch_country: request[:ch_country],
        )
      end

      # checks if all card data is present, see bwlow
      basic_field_validations!
      validation_error!(ResponseCode::RC_VALIDATION_ERROR, append: 'systan') unless systan.to_i > 0
      validation_error!(ResponseCode::RC_UNSUPPORTED_TRANSACTION_TYPE, append: "#{transaction_type}") unless transaction_type == 'authorize' || transaction_type == 'purchase'
      validation_error!(ResponseCode::RC_DUPLICATE_TRANSACTION) if Transaction.where(terminal_id: terminal_id, batch_id: terminal_batch_id, systan: systan).where{ created_at > Time.now - Transaction::SYSTAN_TIMEOUT }.count > 1

      # PAN: Primary account numbers are unique identifiers for different payment cards like credit and debit cards
      pan_validations!
      # HOTFIX: diners in production seems to process chip cards as magstripe
      if ctx.cc_helper.brand != 'diners'
        magstripe_validations! if request[:card_data_entry] == 'magstripe' # But not magstripe_cless! Those seemingly have funny service codes :-(
      end
      emv_validations! if request[:card_data_entry] =~ /emv_?/
      pin_validations! if request[:cardholder_authentication] == 'online pin'

      installments_validations! if trx.installments.to_i > 0

      dcc_validations! if request[:dcc_rrn]
      gw_prepare! unless validation_error
    end

    def commit
      super

      gw_commit!

      AppCallback::RunAll[ctx, callback: 'commit']
      ctx.trx = store_transaction :response, template: trx
      gw_rollback! if reversible_gateway_error?

      ctx.response = build_api_response
    end

    def rollback e
      super
      gw_rollback!
    end

    def on_error e = nil
      super e

      ctx.trx ||= store_transaction(:request, ignore_errors: true)
      ctx.trx = store_transaction(:response, template: trx, ignore_errors: true, response_code: error_response_code(e))

      ctx.response = build_api_response error: error_response_code(e)
    end


    private

    def should_allow_dcc?
      request[:dcc_accepted_by_client] && request[:dcc_rrn] && dcc_trx.try(:status) == 'approved'
    end

    def build_api_response options = {}
      error = options.delete(:error)
      custom_response = acq_response.custom

      rc = error || acq_response.response_code || ResponseCode::RC_UNKNOWN_ERROR

      rv = {
        acquirer: acquirer_logid,
        tacq: tacq_logid,
        mid: tacq_mid,
        tid: tacq_tid,
        authenticity_token: request[:authenticity_token],
        systan: trx.systan,
        approval_code: trx.approval_code,
        emv_data: acq_response.emv_data.try(:slice, *NECESSARY_EMV_RESPONSE_FIELDS), # we do an exception here to prevent a decryption process
        reference_number: trx.reference_number,
        acq_reference_number: acq_response.reference_number,
        acquirer_response_code: trx.acq_response_code,
        acquirer_response_message: trx.acq_response_message,
        response_code: rc.response_code,
        response_message: rc.response_message,
        status: trx.status,
        transaction_type: trx.transaction_type,
        authorized_amount: trx.amount,
        request_amount: trx.custom_attributes[:acq_response_custom_attributes]["request_amount"]
      }

      if custom_response
        rv.merge!(custom: custom_response)
      end

      rv.merge!(dcc_response_fields)
      if rc == ResponseCode::RC_VOICE_REFERRAL
        raise "acq_response.voice_referral_phone_no is missing" if InfoSwitch.development_system? and !acq_response.voice_referral_phone_no.present?
        rv.merge!(voice_referral_phone_no: acq_response.voice_referral_phone_no)
      end

      if rc == ResponseCode::RC_GATEWAY_ERROR
        log_and_go do
          raise ClientApi::V10::GatewayError.new("transaction declined due to gateway error: " + acquirer_logid)
        end
      end

      if error
        rv.merge!({
          error: error.response_message,
        })
      end

      rv.merge!(trx_id: trx.id) if ::InfoSig.env?(:test)

      rv
    end

    def basic_field_validations!
      # card_data_entry
      unless ['emv', 'magstripe', 'fallback', 'keyed', 'emv_cless', 'fallback_cless', 'magstripe_cless', 'e-commerce', 'moto'].include?(request[:card_data_entry])
        validation_error!(ResponseCode::RC_VALIDATION_ERROR, append: 'card_data_entry is not on list')
      end
      if terminal.try(:ecommerce?) ^ ['e-commerce', 'moto'].include?(request[:card_data_entry])
        validation_error!(ResponseCode::RC_VALIDATION_ERROR, append: 'card_data_entry is invalid for terminal')
      end

      # cardholder_authentication
      unless ['signature', 'offline pin', 'online pin', 'cvv', 'nocvm', '3d-secure', '3d-secure2', 'ver_by_dev'].include?(request[:cardholder_authentication])
        validation_error!(ResponseCode::RC_VALIDATION_ERROR, append: 'cardholder_authentication is not on list')
      end
    end

    def dcc_validations!
      validation_error!(ResponseCode::RC_DCC_TRANSACTION_NOT_FOUND) and return unless dcc_trx
      validation_error!(ResponseCode::RC_TRANSACTION_NOT_AUTHORIZED_FOR_DCC) unless should_allow_dcc?
      validation_error!(ResponseCode::RC_DCC_AMT_OR_CURRENCY_MISMATCH) if request[:amount] != dcc_trx.amount || request[:currency] != dcc_trx.currency
      validation_error!(ResponseCode::RC_DCC_CARD_MISMATCH) if trx.hashed_pan != dcc_trx.hashed_pan
    end

    def installments_validations!
      installment_options = build_installment_options
      validation_error!(installment_options[:error]) and return if installment_options[:error]
    end

    def dcc_trx
      @dcc_trx ||= Transaction.where(
        terminal_id: terminal_id,
        reference_number: request[:dcc_rrn],
        transaction_type: 'dcc',
        status: 'approved',
        direction: 'response'
      ).last
    end

    def trx_history
      if terminal
        @trx_history ||= terminal_transactions_dataset.where(id: request[:dcc_rrn]).first.try(:history)
      end
    end

    def magstripe_validations!
      validation_error!(ResponseCode::RC_MAGSTRIPE_WITH_EMV_CARD) if track2_helper.emv_capable?
    end

    def emv_validations!
      validation_error!(ResponseCode::RC_EMV_VALIDATION_ERROR, append: "no EMV data") and return unless request[:emv_data]

      if ctx.cc_helper.brand == 'amex'
        NECESSARY_AMEX_EMV_REQUEST_FIELDS.each do |tag|
          validation_error!(ResponseCode::RC_EMV_VALIDATION_ERROR, append: "EMV data tag #{tag} is missing") unless request[:emv_data][tag]
        end
      else
        NECESSARY_EMV_REQUEST_FIELDS.each do |tag|
          validation_error!(ResponseCode::RC_EMV_VALIDATION_ERROR, append: "EMV data tag #{tag} is missing") unless request[:emv_data][tag]
        end
      end

      if request[:card_data_entry] == 'emv_cless'
        NECESSARY_EMV_CONTACTLESS_FIELDS.each do |tag|
          validation_error!(ResponseCode::RC_EMV_VALIDATION_ERROR, append: "Contactless EMV data tag #{tag} is missing") unless request[:emv_data][tag]
        end
      end
    end

    def pin_validations!
      validation_error!(ResponseCode::RC_PIN_VALIDATION_ERROR, append: "No PIN block") and return unless request[:pin_block]
      validation_error!(ResponseCode::RC_PIN_VALIDATION_ERROR, append: "Unsupported PIN block format") if request[:pin_block] && !Gateway::Crypto::SUPPORTED_PIN_BLOCK_FORMATS.include?(request[:pin_block_format])
    end


  end

end
