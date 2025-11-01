module Girasol
  class VidanovaPos < Girasol::BaseGirasol
    include Gateway::Iso8583Helper
    Gateway::Registry.gateways.add('Girasol::VidanovaPos' => self)

    # Maestro BIN:
    #   589119
    # Mastercard Debit:
    #   557501

    # A refund call:
    #   ClientApi::V10::Refund.call(Refund.mock_object(t: Transaction[36]))

    def self.create_mock_acquirer
      Acquirer.create_mock('vidanova-pos', gateway: 'Girasol::VidanovaPos')
    end

    # AuthorizeOrPurchase[Girasol::VidanovaPos::mock_purchase_object(card_logid: :vidanova_VI_installments_1)]
    def self.mock_purchase_object options = {}
      terminal = options.delete(:terminal) || Terminal.where(name: 'Development Vidanova').first
      account_type = options.delete(:account_type)
      credit_debit = options.delete(:credit_debit)

      custom = {
        custom: {
          'account_type' => account_type,
          'credit_debit' => credit_debit
        }
      }
      unless custom[:custom].values.detect{|v| v.present?}
        custom = {}
      end

      mock_options = {
        authenticity_token: terminal.authenticity_token,
        transaction_type: 'purchase',
        currency: '191',
      }.
        merge(custom).
        merge(options)

      ClientApi::V10::AuthorizeOrPurchase.mock_object(mock_options)
    end

    # prepare_t = PrepareTransaction[Girasol::VidanovaPos::mock_prepare_object(card_logid: :MC_2xxx_1)) ; ctx = AuthorizeOrPurchase[Girasol::VidanovaPos::mock_purchase_object(dcc_t: Transaction.last, card_logid: :MC_2xxx_1]]
    def self.mock_prepare_object options = {}
      terminal = options.delete(:terminal) || Terminal.where(name: 'Development Vidanova').first

      mock_options = {
        authenticity_token: terminal.authenticity_token,
        transaction_type: 'prepare',
        exp_transaction_type: 'purchase',
        currency: '191'
      }.
        merge(options)

      ClientApi::V10::PrepareTransaction.mock_object(mock_options)
    end


    ACQ_INSTITUTION_CODE = '99999191405'
    ACQ_PHONE_NUMBER = '01/6666-666'
    ACQ_COUNTRY_CODE = '191'
    PIN_CAPTURE_CODE = '05'

    alias_method :fl, :force_length


    # @return [ClientApi::V10::Context]
    def prepare
      super
      return ctx if transaction_type == 'prepare'

      if ctx.acq_request.installments.to_i > 0
        validation_error!(ResponseCode::RC_UNSUPPORTED_TRANSACTION_TYPE, prepend: 'Vidanova', append: 'installments')
      end

      if not ['authorize', 'purchase', 'refund', 'technical_reversal', 'auto_reversal', 'void', 'capture'].include?(transaction_type)
        validation_error!(ResponseCode::RC_UNSUPPORTED_TRANSACTION_TYPE, prepend: 'Vidanova', append: transaction_type)
      end

      ctx
    end

    # @return [ClientApi::V10::Context]
    def commit
      acq_response.set(acq_request)

      if ['authorize', 'purchase'].include? transaction_type
        acq_response.set authorization(ctx, acq_request)
      elsif ['technical_reversal', 'auto_reversal', 'void'].include? transaction_type
        acq_response.set reversal(acq_request)
      elsif transaction_type == 'refund'
        if acq_request.pan.present? # new_business_date?
          acq_response.set authorization(ctx, acq_request)
        else
          acq_response.set reversal(acq_request)
        end
      elsif transaction_type == 'capture'
        acq_response.set capture(acq_request)
      elsif transaction_type == 'prepare'
        # do nothing
      else
        raise "unhandled scenario for transaction_type #{transaction_type}"
      end

      ctx
    end

    # @return [ClientApi::V10::Context]
    def rollback
      return ctx if transaction_type == 'prepare'

      if transaction_type =~ /_reversal/
        initiate_saf_autoreversal(ctx.template_transaction) if ctx.template_transaction
      else
        initiate_saf_autoreversal(ctx.trx)
      end

      ctx
    end


    private


    # @param [Gateway::Helpers::AcqRequest] areq
    # @return [Gateway::Helpers::AcqResponse]
    def authorization ctx, areq
      req = Gateway::Helpers::IsoMsg.new

      acq_trx_type = build_acq_trx_type(ctx, areq)

      req.mti = acq_trx_type[:mti]
      req.acquirer = acquirer_logid

      if areq.dcc_transaction
        dcc = (areq.dcc_transaction.acq_response_custom_attributes || {})['dcc'] || {}
      end

      outgoing_pin_block = nil
      if areq.pin_block
        outgoing_pin_block = translate_pin({
          incoming_pan: areq.pan,
          incoming_pin_block: areq.pin_block,

          outgoing_key: ctx.acquirer.pin_key_label,
          outgoing_pin_format: "ISO0",
        }).upcase
      end

      outgoing_emv_data = build_fld_55 ctx, areq

      req[2] = areq.pan
      ctx.filter_pan req[2]
      req[3] = acq_trx_type[:proccode]
      req[4] = areq.amount                       # trx amount
      # req[5] = areq.amount                      # settle amount # FUNNY DCC Vidanova
      req[7] = Time.now.strftime("%m%d%H%M%S")   # transmission date & time
      # req[9]  # settlement conversion rate
      req[11] = acquirer.get_new_systan                       # acquirer systan
      req[12] = to_date(areq.created_at).strftime("%H%M%S") # transaction time (for refunds matching)
      req[13] = to_date(areq.created_at).strftime("%m%d")   # transaction date (for refunds matching)
      req[14] = areq.expiration_date             # expiration date, MMYY
      req[18] = tacq_mcc
      # req[19] = ACQ_COUNTRY_CODE               # FUNNY DCC Vidanova
      req[22] = areq.pos_entry_mode              # point of service entry mode
      # req[24] netword id, optional
      req[25] = '00'                             # POS COND CODE, 00 = card present, 01 = card not present, ...
      req[26] = PIN_CAPTURE_CODE
      # DE28 Should be populated as following D (for debit/credit indicator) + TransActivityFee (from DCC inquiry reply)
      req[28] = "D#{dcc['TransActivityFee']}" if areq.dcc_transaction
      req[32] = ACQ_INSTITUTION_CODE
      req[35] = areq.track2
      ctx.filter_track2 req[35]
      req[37] = fl(areq.reference_number.to_i, 12)
      req[38] = areq.approval_code if areq.offline && areq.approval_code
      req[41] = tacq_tid                 # TID
      req[42] = tacq_mid                 # MID
      req[43] = fl(tacq_name.to_s, 23) + fl(tacq_city.to_s, 13) + "  " + fl(tacq_country.to_s, 2)
      req[49] = fl(areq.currency.to_i, 3) # trx currency code
      # req[50] = areq.currency           # settlement currency code # FUNNY DCC Vidanova
      req[52] = "%raw:#{outgoing_pin_block}%" if outgoing_pin_block
      ctx.filter_other outgoing_pin_block
      req[55] = "%raw:#{outgoing_emv_data}%" if outgoing_emv_data
      fld_120 = build_fld_120(areq)
      req[120] = fld_120 if fld_120
      req[124] = "ATD0020T" # POS with pin entry, key & emv capabilities


      # go online
      resp = api_call req

      rv = Gateway::Helpers::AcqResponse.new
      rv.emv_data = areq.emv_data.dup
      rv.emv_data.merge!(Gateway::Helpers::EmvData.from_ber_tlv(resp[55])) if resp[55]

      rv.systan = resp[11]
      rv.reference_number = resp[37].to_s.strip
      rv.approval_code = resp[38] unless trx.offline
      rv.acq_response_code = resp[39]
      rv.acq_response_message = map_acq_response_code_to_acq_response_message resp[39]
      rv.response_code = map_response_code resp

      rv
    end

    # @param [Gateway::Helpers::AcqRequest] areq
    # @return [Gateway::Helpers::AcqResponse]
    def reversal areq
      req = Gateway::Helpers::IsoMsg.new
      req.mti    = '0400'
      req.mti[3] = 1 if areq.retry
      req.acquirer = acquirer_logid

      oresp = self.oresp || Gateway::Helpers::IsoMsg.new

      req[2] = oreq[2]                   # PAN
      ctx.filter_pan req[2]
      req[3] = oreq[3]                   # processing code
      req[4] = oreq[4]                   # trx amount
      req[5] = oreq[5]                   # trx amount
      req[7] = Time.now.strftime("%m%d%H%M%S")   # transmission date & time
      req[8] = oreq[8]
      req[11] = acquirer.get_new_systan                       # acquirer systan
      req[12] = areq.created_at.strftime("%H%M%S") # transaction time (for req/resp matching)
      req[13] = areq.created_at.strftime("%m%d")   # transaction date (for req/resp matching)
      req[14] = oreq[14]                                    # expiration date
      req[15] = areq.created_at.strftime("%m%d")   # settlement date
      req[19] = oreq[19]                                    # acquirer country code
      req[22] = oreq[22]                                    # point of service entry mode
      req[24] = oreq[24]          # network id
      req[25] = oreq[25]          # POS condition code
      req[26] = oreq[26] if oreq[26]         # POS PIN capture code
      req[32] = oreq[32]          # ACQ institution id
      # req[35] = oreq[35]                 # track 2
      req[37] = oreq[37]                 # reference number
      req[38] = oresp[38] || oreq[38]    # approval code ????
      if transaction_type =~ /_reversal/
        req[39] = '68'                     # "Response received too late"
      else
        req[39] = '17'                     # "Customer cancellation"
      end
      req[41] = oreq[41]                 # TID
      req[42] = oreq[42]                 # MID
      req[43] = oreq[43]
      req[49] = oreq[49]                 # trx currency code
      req[50] = oreq[50]                 # settlement currency code
      req[90] = build_original_data_elements oreq
      # TODO: replacement amounts for partial reversals etc

      # go online
      resp = api_call req

      rv = Gateway::Helpers::AcqResponse.new

      rv.systan = resp[11]
      rv.reference_number = resp[37].to_s.strip
      rv.approval_code = ot.approval_code
      rv.acq_response_code = resp[39]
      rv.acq_response_message = map_acq_response_code_to_acq_response_message resp[39]
      rv.response_code = map_response_code resp

      rv
    end

    # @param [Gateway::Helpers::AcqRequest] areq
    # @return [Gateway::Helpers::AcqResponse]
    def capture areq
      req = Gateway::Helpers::IsoMsg.new
      req.mti    = '0220'
      req.mti[3] = 1 if areq.retry
      req.acquirer = acquirer_logid

      rv = Gateway::Helpers::AcqResponse.new

      rv.reference_number = ot.reference_number
      rv.approval_code = ot.approval_code
      rv.systan = nil
      rv.acq_response_code = nil
      rv.acq_response_message = nil
      rv.response_code = ResponseCode::RC_APPROVED

      rv
    end

    def map_response_code resp
      rc = resp[39]

      if [ '00', '11', '32', 'N2', 'N4', 'N6' ].include?(rc)
        ResponseCode::RC_APPROVED
      elsif rc == '05'
        ResponseCode::RC_ISSUER_DO_NOT_HONOR
      elsif rc == '51'
        ResponseCode::RC_ISSUER_INSUFFICIENT_FUNDS
      elsif rc == '54'
        ResponseCode::RC_ISSUER_EXPIRED_CARD
      elsif rc == '55'
        ResponseCode::RC_INCORRECT_PIN
      elsif rc == '61'
        ResponseCode::RC_ISSUER_EXCEEDS_AMOUNT_WITHDRAW_LIMIT
      elsif rc == '65'
        ResponseCode::RC_MAXIMUM_NUMBER_OF_TIMES_USED
      elsif [ 'XX' ].include?(rc)
        ResponseCode::RC_GATEWAY_ERROR
      elsif ISSUER_DECLINED_RESPONSE_CODES.include?(rc)
        ResponseCode::RC_ISSUER_DECLINED
      else
        ResponseCode::RC_DECLINED
      end
    end

    # 01-04   4   Original MTID MTID of the original transaction.
    # 05-10   6   Original STAN DE-11 of the original transaction.
    # MY NOTE: Euronet messed up here: DE-12 is hhmmss & DE-13 is MMDD but I assume this is what
    # they meant:
    # 11-14   4   Original Local Transaction Date DE-13 of the original transaction, MMDD.
    # 15-20   6   Original Local Transaction Time DE-12 of the original transaction, hhmmss.
    # 21-31  11   Original Acquiring Institution ID DE-32 of the original transaction.
    # 32-42  11   Original Forwarding Institution ID All 0s (DE-33 not used).
    def build_original_data_elements areq
      areq.mti +                  # original mtid
        fl(areq[11].to_i, 6) +    # original systan
        fl(areq[13].to_i, 4) +    # MMDD => local transaction date => DE-13
        fl(areq[12].to_i, 6) +    # hhmmss => local transaction time => DE-12
        fl(areq[32].to_i, 11) +   # Acquiring institution ID
        fl(areq[33].to_i, 11)     # Forwarding institution ID => zeros since it's not sent
    end

    def build_fld_120 areq
      rv = {
      }

      to_extended_data_tlv(rv)
    end

    def to_extended_data_tlv hash
      return nil if hash.empty?

      rv = ''
      hash.each do |k, v|
        raise "invalid length of field #{k}" unless k.length == 3
        v_s = v.to_s

        rv << k
        rv << fl(v_s.length, 3)
        rv << v_s
      end

      rv
    end

    def from_extended_data_tlv tlv_string
      s = tlv_string.to_s.scan(/./)
      rv = {}

      while s.length > 0
        tag = s.shift(3).join; raise "not enough bytes left for 'tag'" if tag.length != 3
        len = s.shift(3).join; raise "not enough bytes left for 'len'" if len.length != 3
        value = s.shift(len.to_i); raise "not enough bytes left for 'value'" if value.length != len.to_i
        rv[tag] = value.join
      end

      rv
    end

    def build_fld_55 ctx, areq
      return nil unless areq.emv_data.is_a?(Hash)

      emv_tags = []

      if ctx.cc_brand == 'master' || ctx.cc_brand == 'maestro'
        emv_tags = [ '82', '5F34', '95', '9A', '9C', '9F02', '9F03', '9F08', '9F09', '9F10', '9F1E', '9F26', '9F33', '9F34', '9F36', '9F37', '9F1A', '5F2A', '9F35', '84', '9F41', '9F27'] +
            [ '9F6E', '9F66', '9F7C' ]
      elsif ctx.cc_brand == 'visa'
        emv_tags = [ '82', '5F34', '95', '9A', '9C', '9F02', '9F03', '9F08', '9F09', '9F10', '9F1E', '9F26', '9F33', '9F34', '9F36', '9F37', '9F1A', '5F2A', '9F35', '84', '9F41'] +
          [ '9F6E', '9F66', '9F7C' ]
      else
        raise "unhandled cc_brand #{ctx.cc_brand}"
      end

      Gateway::Helpers::EmvData.new(areq.emv_data.slice(*emv_tags)).to_ber_tlv
    end

    def build_acq_trx_type(ctx, areq)
      acq_trx_type = acq_transaction_type

      if account_type == 'savings'
        account_type_indicator = '10'
      elsif account_type == 'checking'
        account_type_indicator = '20'
      else
        account_type_indicator = '00'
      end

      # ['authorize', 'purchase', 'refund', 'technical_reversal', 'auto_reversal', 'void', 'capture']
      if acq_trx_type == 'authorize'
        {mti: '0100', proccode: "00#{account_type_indicator}00"}
      elsif acq_trx_type == 'purchase'
        {mti: '0200', proccode: "00#{account_type_indicator}00"}
      elsif acq_trx_type == 'capture'
        {mti: '0100', proccode: "20#{account_type_indicator}00"}
      elsif acq_trx_type == 'refund' || acq_trx_type == 'purchase_rev' || acq_trx_type == 'capture_rev'
        {mti: '0200', proccode: "2000#{account_type_indicator}"}
      else
        raise "can't resolve acq_trx_type for transaction type #{acq_trx_type}"
      end
    end

    def parse_fld_54 fld54
      rv = Hash[
        fld54.split(/(.{20})/).select{|x| x.present?}.                              # an array of balance records
          map{|x| x.split(/(.{2}.{2})(.{3})(.)(.{12})/).select{|x| x.present?} }.   # an array of parsed balance records
          map{|x| [x[0], x]}                                                        # a future hash, with account type + amount type as key
      ]

      rv
    end

    def credit_debit
      (acq_request.original_transaction&.request_custom_attributes || {})['credit_debit'] ||
        acq_request.custom['credit_debit'] ||
        'unknown'
    end

    def account_type
      (acq_request.original_transaction&.request_custom_attributes || {})['account_type'] ||
        acq_request.custom['account_type'] ||
        'unknown'
    end


    ISSUER_DECLINED_RESPONSE_CODES = [ '05', '51', '54', '55', '62', '75' ]

    RESPONSE_CODES = {
      "00" => "Approved or completed successfully. (A)",
      "03" => "Invalid merchant. (D)",
      "04" => "Pick-up. (C)",
      "05" => "Do not honor. (D)",
      "06" => "Error. (D)",
      "07" => "Pick-up card special condition. (C)",
      "08" => "Processor Down (D)",
      "09" => "Invalid Card Number (D)",
      "10" => "Module Processing Error (D)",
      "11" => "Approved (VIP). (A)",
      "12" => "Invalid transaction. (D)",
      "13" => "Invalid amount. (D)",
      "14" => "Invalid card number (no such number). (D)",
      "15" => "No such issuer. (D)",
      "17" => "Customer cancellation. (D)",
      "20" => "Invalid response. (D)",
      "21" => "No action taken. (D)",
      "22" => "Suspected malfunction. (D)",
      "30" => "Format error. (D)",
      "31" => "Bank not supported by switch. (D)",
      "32" => "Completed partially. (A)",
      "33" => "Expired card, capture. (C)",
      "34" => "Suspected fraud, capture. (C)",
      "35" => "Card acceptor contact acquirer, capture. (C)",
      "36" => "Restricted card, capture. (C)",
      "37" => "Card acceptor call acquirer security, capture. (C)",
      "38" => "Allowable PIN tries exceeded, capture. (C)",
      "39" => "No credit account. (D)",
      "40" => "Requested function not supported. (D)",
      "41" => "Lost card, capture. (C)",
      "42" => "No universal account. (D)",
      "43" => "Stolen card, capture. (C)",
      "51" => "Not sufficient funds. (D)",
      "52" => "No checking account. (D)",
      "53" => "No savings account. (D)",
      "54" => "Expired card, decline. (D)",
      "55" => "Incorrect personal identification number. (D)",
      "56" => "No card record. (D)",
      "57" => "Transaction not permitted to cardholder. (D)",
      "58" => "Transaction not permitted to terminal. (D)",
      "59" => "Suspected fraud, decline. (D)",
      "60" => "Card acceptor contact acquirer, decline. (D)",
      "61" => "Exceeds withdrawal amount limit. (D)",
      "62" => "Restricted card, decline. (D)",
      "63" => "Security violation. (D)",
      "65" => "Exceeds withdrawal frequency limit. (D)",
      "66" => "Card acceptor call acquirer’s security department. (D)",
      "67" => "Hard capture (requires card pick up at ATM). (C)",
      "75" => "Allowable number of PIN tries exceeded, decline. (D)",
      "84" => "Exceeds cash back limit. (D)",
      "90" => "Cutoff is in process. (D)",
      "91" => "Issuer or switch is inoperative. (D)",
      "92" => "No routing available. (D)",
      "93" => "Cannot complete transaction. Violation of law. (D)",
      "94" => "Duplicate transmission. (D)",
      "95" => "Reconcile error. (D)",
      "96" => "System malfunction. (D)",
      "NN" => "SECURITY ERROR DURING CVV (D)",
      "N0" => "INVALID CVV2 (D)",
      "N1" => "CVC1 & CVC2 NOT PRESENT (D)",
      "N2" => "CVC1 GOOD/CVC2 NOT PRESENT (A)",
      "N3" => "CVC1 BAD/CVC2 NOT PRESENT (D)",
      "N4" => "CVC1 NOT PRESENT CVC2 GOOD (A)",
      "N5" => "CVC1 NOT PRESENT CVC2 BAD (D)",
      "N6" => "CVC1 GOOD/CVC2 GOOD (A)",
      "N7" => "CVC1 GOOD/CVC2 BAD (D)",
      "N8" => "CVC1 BAD/CVC2 GOOD (D)",
      "N9" => "CVC1 BAD/CVC2 BAD (D)",
    }.merge(
      "XX" => "jSecModule Error"
    )

    def acq_response_codes_map rc
      RESPONSE_CODES[rc]
    end

  end
end
