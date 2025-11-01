module Girasol
  class VidanovaFdmsEcomm < Girasol::BaseGirasol
    include Gateway::Iso8583Helper
    Gateway::Registry.gateways.add('Girasol::VidanovaFdmsEcomm' => self)

    alias_method :fl, :force_length

    # A refund call:
    #   ClientApi::V10::Refund.call(Refund.mock_object(t: Transaction[36]))

    def self.create_mock_acquirer
      Acquirer.create_mock('vidanova-fdms-ecomm', gateway: 'Girasol::VidanovaFdmsEcomm')
    end

    def self.create_mock_terminal
      Terminal.create_mock(
        name: 'Development VidanovaFdmsEcomm',
        location_indicator: 'e-commerce',
        tacq: {
          city: 'Zagreb', country: 'HR', postal_code: '10000', name: 'TEST SHOP', mcc: '5411', mid: '47847487438734'
        },
        acq: {
          logid: 'vidanova-fdms-ecomm',
          name: 'Vidanova Fdms Ecomm',
          manages_link_uptime: false,
          jsecmodule_node: 'jsecmodule',
          jsecmodule_url: 'https://jsecmodule.wii.me/vidanova-fdms-ecomm',
          gateway: 'Girasol::VidanovaFdmsEcomm'
        }
      )
    end

    # AuthorizeOrPurchase[Girasol::VidanovaFdmsPos.mock_purchase_object(card_logid: :default, terminal: Terminal[11], account_type: 'checking')]
    def self.mock_purchase_object options = {}
      terminal = options.delete(:terminal) || Terminal.where(name: 'Development Vidanova FDMS').first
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

    # prepare_t = PrepareTransaction[Girasol::VidanovaFdmsPos::mock_prepare_object(card_logid: :MC_2xxx_1)) ; ctx = AuthorizeOrPurchase[Girasol::VidanovaFdmsPos::mock_purchase_object(dcc_t: Transaction.last, card_logid: :MC_2xxx_1]]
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

    # @return [ClientApi::V10::Context]
    def prepare
      super
      if ['authorize', 'purchase'].include?(transaction_type)
        acq_request.pos_entry_mode = '0010'
      end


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
        if new_business_date?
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
      rv = Gateway::Helpers::AcqResponse.new

      acq_trx_type = build_acq_trx_type(ctx, areq)

      req.mti = acq_trx_type[:mti]
      req.acquirer = acquirer_logid

      if areq.dcc_transaction
        dcc = (areq.dcc_transaction.acq_response_custom_attributes || {})['dcc'] || {}
      end

      rv.reference_number = "0000#{fl(tacq_tid.to_i % 10^2, 2)}#{fl(areq.systan.to_i % 10^6, 6)}"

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
      req[22] = fl(areq.pos_entry_mode.to_i, 4)  # point of service entry mode
      req[24] = fl('051'.to_i, 4)                # Latam network
      req[25] = '59'                             # POS COND CODE, 00 = card present, 01 = card not present, 59 e-comm...
      req[25] = '08' if moto?
      # req[26] = PIN_CAPTURE_CODE
      req[31] = "0" # 0 - auth only, 1 - auth+capture, 2 - capture-only # Bit 31 - You are not host capture so you will either send bit 31 as 0 or not send it at all
      req[37] = fl(areq.reference_number.to_i, 12)
      # req[37] = rv.reference_number
      req[38] = areq.approval_code if areq.offline && areq.approval_code
      req[41] = fl(tacq_tid.to_i, 8)     # TID
      req[42] = fl(tacq_mid.to_i, 15)    # MID
      # req[43] = fl(tacq_name.to_s, 23) + fl(tacq_city.to_s, 13) + "  " + fl(tacq_country.to_s, 2)
      req[49] = fl(areq.currency.to_i, 4) # trx currency code
      req[59] = fl(tacq_postal_code.to_s, 9)
      req[60] = build_de60(areq)
      build_de63(ctx, req)

      # go online
      resp = api_call req
      parse_de63 resp

      rv.systan = resp[11]
      rv.reference_number = resp[37].to_s.strip
      rv.approval_code = resp[38] unless trx.offline
      rv.acq_response_code = resp[39]
      rv.acq_response_message = build_acq_response_message(resp)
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
      req[7] = Time.now.strftime("%m%d%H%M%S")   # transmission date & time
      req[11] = acquirer.get_new_systan                       # acquirer systan
      req[12] = areq.created_at.strftime("%H%M%S") # transaction time (for req/resp matching)
      req[13] = areq.created_at.strftime("%m%d")   # transaction date (for req/resp matching)
      req[14] = oreq[14]                                    # expiration date
      req[18] = oreq[18]
      req[22] = oreq[22]                                    # point of service entry mode
      req[24] = oreq[24]
      req[25] = oreq[25]          # POS condition code
      req[31] = oreq[31]
      req[37] = oreq[37]                 # reference number
      req[38] = oresp[38] || oreq[38]    # approval code ????
      # if transaction_type =~ /_reversal/
      #   req[39] = '68'                     # "Response received too late"
      # else
      #   req[39] = '17'                     # "Customer cancellation"
      # end
      req[41] = oreq[41]                 # TID
      req[42] = oreq[42]                 # MID
      req[43] = oreq[43] if oreq[43]
      req[49] = oreq[49]                 # trx currency code
      req[59] = oreq[59]
      req[60] = oreq[60]
      req[63] = oreq[63]

      # TODO: replacement amounts for partial reversals etc

      # go online
      resp = api_call req
      parse_de63(resp)

      rv = Gateway::Helpers::AcqResponse.new

      rv.systan = resp[11]
      rv.reference_number = resp[37].to_s.strip
      rv.approval_code = ot.approval_code
      rv.acq_response_code = resp[39]
      rv.acq_response_message = build_acq_response_message(resp)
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
      rv.acq_response_message = ot.acq_response_message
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

    def parse_de63 resp
      de63_s = resp[63]
      de63_h = Girasol::VidanovaFdms::De63Tables.parse(de63_s)
      resp.set_parsed(63, de63_h)
      resp.set_parsed("63/SD", Girasol::VidanovaFdms::De63TableSDPackager.parse(de63_h['SD'])) if de63_h['SD']

      de63_h
    end

    # .4.40.50. Bit 63 — Field Identifier Tables
    # The construction of Field Identifier tables has two parts, a fixed and a variable part. The first part is a fixed
    # portion providing the total table length and the table identifier. The second part is variable, where fields
    # are provided using the Field Identifier (FID), the data, and a field separator (FS). The field separator (FS)
    # at the end of the last field (FID) is not applicable for all FID tables. The fields provided are dependent on
    # the type of transactions being processed.
    #   The Field Separator used for these tables is a hexadecimal ‘1C’.
    def build_de63 ctx, req
      de63_h = {}
      cc_brand = ctx.cc_helper.brand

      if cc_brand == 'visa'
        de63_h['14'] = build_de63_14_visa(ctx)
        de63_h['65'] = build_de63_65(ctx)
        de63_h['VI'] = build_deVI_visa if ['capture', 'authorize', 'purchase'].include? transaction_type
      elsif cc_brand == 'maestro' || cc_brand == 'master'
        de63_h['14'] = build_de63_14_master(ctx)
        de63_h['MC'] = '' # we just tell FDMS that we want this in the response
        de63_h['59'] = build_de63_59(ctx)
      elsif cc_brand == 'amex'
        de63_h['14'] = build_de63_14_amex(ctx)
      else
        validation_error "unsupported cc_brand for link: #{cc_brand}"
      end

      de63_h['60'] = build_de63_60(ctx)
      de63_h['68'] = build_de63_68(ctx) if ['capture', 'authorize', 'purchase'].include? transaction_type
      de63_h['69'] = build_de63_69(ctx)
      de63_h['SD'] = build_de63_SD(ctx)

      req[63] = "%raw:#{Girasol::VidanovaFdms::De63Tables.build(de63_h)}%"
      req.set_parsed(63, de63_h)

      ctx
    end

    def build_de63_68(ctx)
      rv = []

      # Version
      rv << '2'
      # POS device’s capability to handle balance informationresponse messages.
      # 0 — Balance information not supported in responses
      # 1 — Balance information is supported in responses
      rv << '0'
      # POS device’s capability to accept response messageswhich only a portion of the requested amount was approved.
      # 0 — Partial authorization approvals are not supported
      # 1 — Partial authorization approvals are supported.
      rv << '0'

      de63_68_packager.build(rv)
    end

    def build_deVI_visa
      rv = []
      de63_VI_packager.build(rv)
    end

    def build_de63_14_visa(ctx)
      rv = []

      amount = 0
      amount = ctx.acq_request.acq_amount.to_i if ['capture', 'technical_reversal', 'auto_reversal', 'void'].include? transaction_type

      # ACI (Authorization Character. Ind.)  AN1 - this value from 0110 must be returned in 0400
      rv << 'Y' # to the best of our knowledge this does not apply
      # Tran ID (Provided by Issuer) AN15
      rv << fl(' ', 15)
      # Validation Code (Provided by Issuer) AN4
      rv << fl(' ', 4)
      # Market Specific Data Indicator AN1
      rv << ' '
      # RPS AN1
      rv << ' '
      # First Authorized Amount AN12
      rv << fl(amount, 12) # amount authorized
      # Total Authorized Amount AN12
      rv << fl(amount, 12) # amount captured

      de63_14_packager.build(rv)
    end

    def build_de63_14_master(ctx)
      rv = []

      # ACI AN1
      rv << 'Y'    # The value of this from 0110 must be submitted in 0400
      # BankNET Date  AN4
      rv << fl(' ', 4)
      # BankNET Reference AN9
      rv << fl(' ', 9)
      # Filler AN2
      rv << fl(' ', 2)
      # CVC Error Code AN1
      rv << ' '
      # POS Entry Mode Change AN1
      rv << ' '    # The value of this from 0110 must be submitted in 0400
      # Transaction Edit Error Code AN1
      rv << ' '
      # Filler AN1
      rv << ' '
      # Market Specific Data Indicator AN1
      rv << ' '
      # Filler AN13
      rv << fl(' ', 13)
      # Total Authorization Amount AN12
      rv << fl(0.to_i, 12)

      # Only for ACI = I
      # Additional MC Settlement Date AN4
      # rv << fl(' ', 4)
      # Additional MC BankNet Ref No AN 9
      # rv << fl(' ', 9)

      de63_14_packager.build(rv)
    end

    def build_de63_14_amex(ctx)
      rv = []

      # American Express Indicator AN1
      rv << 'X'
      # Tran ID AN15
      rv << fl(' ', 15)
      # Filler AN6
      rv << fl(' ', 6)
      # POS Data AN12
      rv << fl(' ', 12)
      # Filler AN12
      rv << fl(' ', 12)

      de63_14_packager.build(rv)
    end

    def build_de63_SD(ctx)
      rv = {}

      rv['TC'] = '601000000000000'

      Girasol::VidanovaFdms::De63TableSDPackager.build(rv)
    end

    def build_de63_69(ctx)
      rv = []

      # Version AN2         X’30 31’ — Version 01
      rv << '01'
      # Number of Entries   AN1     Number of Servicers contained in the table. Valid values are 1, 2 or 3.
      rv << '1'
      #   Visa ID (First Occurrence)  Hex 1-byte (2 hex digits)   Constant value of Hex “0B” for all card types
      rv << from_hex('0B')
      #   Agent Unique ID (First Occurrence)  AN5 This field contains the value ‘VCIND’   (Visa Checkout).This value is forwarded to issuers to indicate that the transaction was processed through Visa Checkout.
      rv << 'VCIND'
      #     Visa AUAR (First Occurrence)    Hex 6 bytes (12-hex digits)     Visa’s Agent Unique Account Result (AUAR). Note: 6-byte (12 digit hex) Visa AUAR ID. 6 bytes (12-digits) of Hex 0 should be submitted. Example: 00 00 00 00 00 00 This applies to all the card types.
      rv << from_hex('000000000000')
      #     TPP ID (First Occurrence) AN6 Provided by First Data to all TPP and vendors.
      rv << 'TGI842'

      de63_69_packager.build(rv)
    end

    def build_de63_59(ctx)
      rv = []

      ipg_data = ctx.acq_request.ipg_data

      # 0 UCAF data collection is not supported at the merchant’s Web site
      # 1 The merchant supports UCAF data collection and UCAF data must be present and contain an attempted AAV for MasterCard SecureCode.
      # 2 The merchant supports UCAF data collection. UCAF data must be present and contain a fully authenticated AAV. Applicable to In-App.
      # 3 MasterCard E-Commerce, partial shipment or recurring payments initiated with Payment Token.
      # 5 Issuer risk based decisioning
      # 6 Merchant risk based decisioning
      # 7 MasterCard Digital Secure Remote Payment, Partial shipment or recurring payment. Applicable to In-App.
      # id: "UCAF", format: "AN1"
      ucaf = '0'
      ucaf = '2' if ipg_data[:eci] == '01'
      rv << ucaf
      # id: "UCAF Data", format: "B64"  #rv << to_hex( 'jHvn+5YFi1eFARECAAAvNUe6Hv8=' ).upcase.ljust(64, '0')
      rv << to_hex( ipg_data[:cavv] ).upcase.ljust(64, '0')

      de63_59_packager.build(rv)
    end

    def build_de63_60(ctx)
      rv = []
      ipg_data = ctx.acq_request.ipg_data
      cc_brand = ctx.cc_helper.brand

      if cc_brand == 'visa'
        flg = '07' # default non secure ssl encrypted
        flg = '01' if moto?
        flg = '05' if ipg_data[:eci] == '01'
      elsif cc_brand == 'maestro' || cc_brand == 'master'
        flg = '06'
        flg = '05' if ipg_data[:eci] == '01'
      elsif cc_brand == 'amex'
        flg = '07'
        flg = '05' if ipg_data[:eci] == '01'
      else
        validation_error "unsupported cc_brand for link: #{cc_brand}"
      end

      rv << flg
      de63_60_packager.build(rv)
    end

    def build_de63_65(ctx)
      rv = []
      ipg_data = ctx.acq_request.ipg_data

      three_ds_version = ''
      ch_authentication = ctx.acq_request.cardholder_authentication
      if ch_authentication =~ /3d-secure/
        if ch_authentication == '3d-secure'
          three_ds_version = '1'
        elsif ch_authentication == '3d-secure2'
          three_ds_version = '2'
        else
          raise "something is fishy in norway"
        end
      end

      rv << three_ds_version

      # TODO check length CAVV is longer than 20 bytes :(
      rv << to_hex( ipg_data[:cavv][0, 20] ).upcase.ljust(40, '0') # CAVV
      rv << ''.ljust(40, '0') # TAVV

      de63_65_packager.build(rv)
    end

    def de63_VI_packager
      @de63_VI_packager ||= FixedField::Packager.new(Girasol::VidanovaFdms::De63TableDefs::TVI )
    end

    def de63_68_packager
      @de63_68_packager ||= FixedField::Packager.new(Girasol::VidanovaFdms::De63TableDefs::T68 )
    end

    def de63_14_packager
      brand = ctx.cc_helper.brand
      if brand == 'visa'
        @de63_14_packager ||= FixedField::Packager.new(Girasol::VidanovaFdms::De63TableDefs::T14_VISA)
      elsif brand == 'master' || brand == 'maestro'
        @de63_14_packager ||= FixedField::Packager.new(Girasol::VidanovaFdms::De63TableDefs::T14_MASTER)
      elsif brand == 'amex'
        @de63_14_packager ||= FixedField::Packager.new(Girasol::VidanovaFdms::De63TableDefs::T14_AMEX)
      else
        raise "unhandled brand: #{brand}"
      end
    end

    def de63_69_packager
      @de63_69_packager ||= FixedField::Packager.new(Girasol::VidanovaFdms::De63TableDefs::T69, regexp: {b: '\w\W'})
    end

    def de63_59_packager
      @de63_59_packager ||= FixedField::Packager.new(Girasol::VidanovaFdms::De63TableDefs::T59)
    end

    def de63_60_packager
      @de63_60_packager ||= FixedField::Packager.new(Girasol::VidanovaFdms::De63TableDefs::T60)
    end

    def de63_65_packager
      @de63_65_packager ||= FixedField::Packager.new(Girasol::VidanovaFdms::De63TableDefs::T65)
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
        {mti: '0100', proccode: "00#{account_type_indicator}00"}
      elsif acq_trx_type == 'capture'
        {mti: '0100', proccode: "20#{account_type_indicator}00"}
      elsif acq_trx_type == 'refund'
        {mti: '0200', proccode: "20#{account_type_indicator}00"}
      else
        raise "can't resolve acq_trx_type for transaction type #{acq_trx_type}"
      end
    end

    def build_acq_response_message resp
      resp_63 = resp.get_parsed(63)
      de63_msg = resp_63['22']
      [ map_acq_response_code_to_acq_response_message(resp[39]), de63_msg ].compact.join(' / ')
    end

    # Byte 1:
    #
    # POS Type Value    Description
    # 0  Unspecified
    # 1  Limited-Amount Terminal
    # 2  Unattended Terminal (ATM)
    # 3  Unattended Terminal -- Self-Service Terminal
    # 4  Electronic Cash Register
    # 7  Dial Terminal/Register Device
    # 9  mPOS Acceptance/Mobile device
    #
    # Byte 2:
    # POS (Terminal) Capability Value      Description
    # 0  Unknown
    # 1  Terminal Not Used (eCommerce)
    # 2  Magnetic Stripe Read Capability
    # 5  Integrated Circuit Card Read Capability
    # 6  Contactless Chip Read Capability
    # 7  Contactless Magnetic Stripe Read Capability
    def build_de60 areq
      '01'
    end

    def credit_debit
      acq_request.custom['credit_debit'] || 'unknown'
    end

    def account_type
      acq_request.custom['account_type'] || 'unknown'
    end

    def moto?
      acq_request.card_data_entry == 'moto'
    end

    ISSUER_DECLINED_RESPONSE_CODES = [ '05', '51', '54', '55' ]

    RESPONSE_CODES = {
      '00' => 'Approved',
      '01' => 'Referral',
      '03' => 'Invalid Merchant number or Subscriber doesn\'t exist or is inactive',
      '05' => 'Declined',
      '10' => 'Approved for a lesser amount than what was requested (i.e. partial approval)',
      '12' => 'Invalid Transaction',
      '13' => 'Invalid amount',
      '14' => 'Account Number not on file or Checking Account Number',
      '25' => 'Terminal Not Found',
      '28' => 'File is temporarily unavailable',
      '51' => 'Declined',
      '54' => 'Expired Card',
      '57' => 'Transaction Not Allowed',
      '60' => 'Capture Card -- Call Center',
      '61' => 'Amount Exceeds Limit',
      '63' => 'Decline -- Do not try again',
      '76' => 'Approved (non captured)',
      '85' => 'No reason to decline and may be returned for Visa Online Refund',
      '90' => 'Invalid Term ID',
      '91' => 'Please Retry: Unable to route transaction, Switch or issuer unavailable, System Busy, Timeout or Format Error',
      '94' => 'Duplicate Transaction',
      'C2' => 'CVV2 Declined',
      'CE' => 'System Problem',
      'N3' => 'Invalid Effective Date',
      'NG' => 'Reversal Rejected cannot parse 400 message',
      'NH' => 'Enter lesser amount',
      'NI' => 'Host Security module could not decrypt the PIN block',
      'NJ' => 'Cash Back amount greater than total Transaction amount (bit 4)',
      'NK' => 'Crypto box is offline',
      'NL' => 'Communications link to debit/EBT network gateway is down or responded with a "System Malfunction (96)" message',
      'NM' => 'Debit/EBT network gateway cannot get through to the ISSUER.',
      'NN' => 'Debit/EBT network gateway cannot route card based on Merchant Entitlement',
      'NP' => 'Network Response indicates that Merchant ID / SE is invalid.',
      'NQ' => 'Debit/EBT transaction count exceeds pre-determined limit in specified time/ Withdrawal limit exceeded.',
      'NR' => 'Resubmission of transaction violates debit/EBT network frequency',
      'NS' => 'The authorizing network has a problem decrypting the cryptogram in the request',
      'NU' => 'Insufficient funds',
      'RW' => 'Rev Outside Win',
    }.merge(
      "XX" => "jSecModule Error"
    )

    def acq_response_codes_map rc
      RESPONSE_CODES[rc]
    end

  end
end

InfoSwitch.require_files "./modules/Girasol/gateways/vidanova_fdms/*.rb"
