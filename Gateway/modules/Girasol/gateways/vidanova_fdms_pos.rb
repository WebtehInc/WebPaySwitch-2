module Girasol
  class VidanovaFdmsPos < Girasol::BaseGirasol
    include Gateway::Iso8583Helper
    Gateway::Registry.gateways.add('Girasol::VidanovaFdmsPos' => self)

    alias_method :fl, :force_length

    # A refund call:
    #   ClientApi::V10::Refund.call(Refund.mock_object(t: Transaction[36]))

    def self.create_mock_acquirer
      Acquirer.create_mock('vidanova-fdms-pos', gateway: 'Girasol::VidanovaFdmsPos')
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
      return ctx if transaction_type == 'prepare'

      if ctx.acq_request.installments.to_i > 0
        validation_error!(ResponseCode::RC_UNSUPPORTED_TRANSACTION_TYPE, prepend: 'Vidanova', append: 'installments')
      end

      if not ['authorize', 'purchase', 'refund', 'technical_reversal', 'auto_reversal', 'void', 'capture', 'adjustment'].include?(transaction_type)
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
        acq_response.set reversal(ctx, acq_request)
      elsif transaction_type == 'refund'
        if acq_request.pan.present? # new_business_date?
          acq_response.set authorization(ctx, acq_request)
        else
          acq_response.set reversal(ctx, acq_request)
        end
      elsif transaction_type == 'capture'
        acq_response.set capture(acq_request)
      elsif transaction_type == 'adjustment'
        acq_response.set adjustment(acq_request)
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
      # req[23] = fl(areq.emv_data['5F34'].to_i, 3) if areq.emv_data['5F34']
      # req[23] = fl(areq.emv_data['5F34'].to_i, 3) unless areq.emv_data['5F34'].empty?
      req[23] = fl(areq.emv_data['5F34'].to_i, 3) if areq.emv_data['5F34'].present?
      req[24] = fl('051'.to_i, 4)                # Latam network
      req[25] = '00'                             # POS COND CODE, 00 = card present, 01 = card not present, ...
      # req[26] = PIN_CAPTURE_CODE
      # FIXME
      # value for DE31 depends on transaction
      # req[31] = "1" # 0 - auth only, 1 - auth+capture, 2 - capture-only # Bit 31 - You are n
      req[31] = acq_trx_type[:acqrefdata]
      req[35] = areq.track2 if areq.track2
      ctx.filter_track2 req[35]
      req[37] = fl(areq.reference_number.to_i, 12)
      # req[37] = rv.reference_number
      req[38] = areq.approval_code if areq.offline && areq.approval_code
      req[41] = fl(tacq_tid.to_i, 8)     # TID
      req[42] = fl(tacq_mid.to_i, 15)    # MID
      # req[43] = fl(tacq_name.to_s, 23) + fl(tacq_city.to_s, 13) + "  " + fl(tacq_country.to_s, 2)
      req[49] = fl(areq.currency.to_i, 4) # trx currency code
      req[52] = "%raw:#{outgoing_pin_block}%" if outgoing_pin_block
      ctx.filter_other outgoing_pin_block
      req[55] = "%raw:#{outgoing_emv_data}%" if outgoing_emv_data.present?
      req[59] = fl(tacq_postal_code.to_s, 9)
      req[60] = build_de60(areq)
      build_de63(ctx, req, areq)

      # go online
      resp = api_call req, timeout: 43.seconds
      parse_de63 resp

      rv.emv_data = areq.emv_data.dup
      rv.emv_data.merge!(Gateway::Helpers::EmvData.from_ber_tlv(resp[55])) if resp[55]

      # partial approval, underpaid trx
      if resp[39] == '10'
        rv.authorized_amount = resp[4].to_i
        rv.custom_attributes ||= {}
        rv.custom_attributes['request_amount'] = areq.amount
      end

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
    def reversal ctx, areq
      req = Gateway::Helpers::IsoMsg.new
      req.mti    = '0400'
      req.mti[3] = 1 if areq.retry
      req.acquirer = acquirer_logid

      if ['refund', 'technical_reversal'].include?(transaction_type) && areq.emv_data.present?
        outgoing_emv_data = build_fld_55 ctx, areq
        fld55 = "%raw:#{outgoing_emv_data}%" if outgoing_emv_data.present?
      else
        fld55 = oreq[55] if oreq[55]
      end

      oresp = self.oresp || Gateway::Helpers::IsoMsg.new

      oreq_systan = oreq[11]
      if acq_transaction_type == 'capture_rev'
        capture_trx = Transaction.where(reference_number: areq.original_transaction.reference_number, transaction_type: 'capture').first
        capture_req = RawMessage.retrieve_last_iso_message capture_trx,  'request' if capture_trx
        oreq_systan = capture_req[11] if capture_req
      end

      last_trx_amount = get_last_trx_amount areq.original_transaction.reference_number

      reversal_amount = areq.amount || oreq[4]
      # partial reversal, pos send just amount to reverse but we send final amount to host
      # last amount minus requested reversal amount
      # TODO check is this expected on pos side
      if areq.amount && areq.amount != last_trx_amount
        reversal_amount = last_trx_amount - areq.amount
      end

      req[2] = oreq[2]                             # PAN
      ctx.filter_pan req[2]
      req[3] = oreq[3]                             # processing code
      req[4] = reversal_amount                     # trx amount
      req[7] = Time.now.strftime("%m%d%H%M%S")     # transmission date & time
      req[11] = oreq_systan                        # acquirer systan
      req[12] = areq.created_at.strftime("%H%M%S") # transaction time (for req/resp matching)
      req[13] = areq.created_at.strftime("%m%d")   # transaction date (for req/resp matching)
      req[14] = oreq[14]                           # expiration date
      req[18] = oreq[18]
      req[22] = oreq[22]                           # point of service entry mode
      req[23] = oreq[23] if oreq[23]
      req[24] = oreq[24]                           # Latam network
      req[25] = oreq[25]                           # POS condition code
      req[31] = acq_transaction_type == 'capture_rev' ? '2' : oreq[31]
      req[37] = oreq[37]                           # reference number
      req[38] = oresp[38] || oreq[38]              # approval code ????
      # if transaction_type =~ /_reversal/
      #   req[39] = '68'                     # "Response received too late"
      # else
      #   req[39] = '17'                     # "Customer cancellation"
      # end
      req[41] = oreq[41]                 # TID
      req[42] = oreq[42]                 # MID
      req[43] = oreq[43] if oreq[43]
      req[49] = oreq[49]                 # trx currency code
      req[55] = fld55 if fld55
      req[59] = oreq[59]
      req[60] = oreq[60]
      build_echoed_de63(ctx, req, oreq, oresp, last_trx_amount) # oreq[63]

      # go online
      resp = api_call req, timeout: 43.seconds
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
      rv = Gateway::Helpers::AcqResponse.new

      acq_trx_type = build_acq_trx_type(ctx, areq)

      last_trx_amount = get_last_trx_amount areq.original_transaction.reference_number

      oresp = self.oresp || Gateway::Helpers::IsoMsg.new

      req.mti = acq_trx_type[:mti]
      req.mti[3] = 1 if areq.retry
      req.acquirer = acquirer_logid

      req[2] = oreq[2] # PAN
      ctx.filter_pan req[2]
      req[3] = acq_trx_type[:proccode]
      req[4] = areq.amount                 # trx amount
      req[7] = oreq[7]                     # transmission date & time
      req[11] = acquirer.get_new_systan    # acquirer systan
      req[12] = oreq[12]                   # transaction time (for refunds matching)
      req[13] = oreq[13]                   # transaction date (for refunds matching)
      req[14] = oreq[14]                   # expiration date, MMYY
      req[18] = oreq[18]
      req[22] = oreq[22]                   # point of service entry mode
      req[23] = oreq[23] if oreq[23]
      req[24] = oreq[24]                   # Latam network
      req[25] = oreq[25]                   # POS COND CODE, 00 = card present, 01 = card not present, ...
      req[31] = acq_trx_type[:acqrefdata]
      req[35] = oreq[35]
      ctx.filter_track2 req[35]
      req[37] = oresp[37]                  # reference number
      req[38] = oresp[38]                  # approval code
      req[39] = oresp[39]                  # response code
      req[41] = oreq[41]                   # TID
      req[42] = oreq[42]                   # MID
      req[49] = oreq[49]                   # trx currency code
      req[55] = oreq[55] if oreq[55]
      req[59] = oreq[59]
      req[60] = oreq[60]
      build_echoed_de63(ctx, req, oreq, oresp, last_trx_amount) # oreq[63]

      # go online
      resp = api_call req, timeout: 43.seconds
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
    def adjustment areq
      req = Gateway::Helpers::IsoMsg.new
      rv = Gateway::Helpers::AcqResponse.new

      acq_trx_type = build_acq_trx_type(ctx, areq)

      oresp = self.oresp || Gateway::Helpers::IsoMsg.new

      req.mti = acq_trx_type[:mti]
      req.mti[3] = 1 if areq.retry
      req.acquirer = acquirer_logid

      # last transaction contain information about current total authorized amount
      # to host we send just difference between pos request adjustment amount and last approved pos request
      # e.g. last pos request approved amount was 100.00 and new pos request is 120.00, 120.00 -100.00 = 20.00, fld4 = 2000
      # see spec page 5-72
      last_trx_amount = get_last_trx_amount areq.original_transaction.reference_number
      adjustment_amount = areq.amount - last_trx_amount

      req[2] = oreq[2] # PAN
      ctx.filter_pan req[2]
      req[3] = acq_trx_type[:proccode]
      req[4] = adjustment_amount           # trx amount
      req[7] = oreq[7]                     # transmission date & time
      req[11] = acquirer.get_new_systan    # acquirer systan
      req[12] = oreq[12]                   # transaction time (for refunds matching)
      req[13] = oreq[13]                   # transaction date (for refunds matching)
      req[14] = oreq[14]                   # expiration date, MMYY
      req[18] = oreq[18]
      req[22] = oreq[22]                   # point of service entry mode
      req[23] = oreq[23] if oreq[23]
      req[24] = oreq[24]                   # Latam network
      req[25] = oreq[25]                   # POS COND CODE, 00 = card present, 01 = card not present, ...
      req[31] = acq_trx_type[:acqrefdata]
      req[35] = oreq[35]
      ctx.filter_track2 req[35]
      req[37] = oresp[37]                  # reference number
      req[38] = oresp[38]                  # approval code
      req[39] = oresp[39]                  # response code
      req[41] = oreq[41]                   # TID
      req[42] = oreq[42]                   # MID
      req[49] = oreq[49]                   # trx currency code
      req[55] = oreq[55] if oreq[55]
      req[59] = oreq[59]
      req[60] = oreq[60]
      build_echoed_de63(ctx, req, oreq, oresp, last_trx_amount) # oreq[63]

      # go online
      resp = api_call req, timeout: 43.seconds
      parse_de63 resp

      rv.systan = resp[11]
      rv.reference_number = resp[37].to_s.strip
      rv.approval_code = resp[38] unless trx.offline
      rv.acq_response_code = resp[39]
      rv.acq_response_message = build_acq_response_message(resp)
      rv.response_code = map_response_code resp

      rv
    end

    def batch_upload tacq_s
      log = []

      first_0520_req = build_0520 tacq_s, header: true
      first_0520_resp = api_call(first_0520_req, no_store: true, timeout: 43.seconds)
      log << first_0520_req
      log << first_0520_resp

      if first_0520_resp[39] == '500'
        return {status: 'approved'}
      else
        return {status: 'declined'}
      end
    ensure
      InfoSwitch.log.info log
    end

    def build_0520 tacq_s, options = {}
      req = Gateway::Helpers::IsoMsg.new
      req.mti = '0520'
      req.acquirer = acquirer_logid

      debits_number = tacq_s.purchase_count + tacq_s.capture_count
      debits_amount = tacq_s.purchase_amount + tacq_s.capture_amount
      debits_rev_amount = tacq_s.capture_rev_amount + tacq_s.purchase_rev_amount
      debits_rev_number = tacq_s.capture_rev_count + tacq_s.purchase_rev_count

      req[7]  = to_date(tacq_s.created_at_with_tz).strftime("%Y%m%d%H%M%S")
      req[11] = acquirer.get_new_systan
      req[12] = to_date(tacq_s.created_at_with_tz).strftime("%Y%m%d%H%M%S")
      req[24] = '500'
      req[28] = to_date(tacq_s.created_at_with_tz).strftime("%Y%m%d000000")
      req[29] = fl(tacq_batch_id, 3)
      req[41] = fl(tacq_tid, 8) # TID
      req[42] = fl(tacq_mid, 15) # MID
      req[50] = '941'
      req[74] = fl(tacq_s.refund_count, 10) # Credits number
      req[75] = fl(tacq_s.refund_rev_count, 10) # Credit reversal number
      req[76] = fl(debits_number, 10) # Debits number
      req[77] = fl(debits_rev_number, 10) # Credit reversal number
      req[86] = fl(tacq_s.refund_amount, 16) # Credit reversal number
      req[87] = fl(tacq_s.refund_rev_amount, 16) # Credit reversal number
      req[88] = fl(debits_amount, 16) # Credit reversal number
      req[89] = fl(debits_rev_amount, 16) # Credit reversal number
      req[94] = fl('ANS1337', 11) # Credit reversal number

      req
    end

    def get_last_trx_amount ref_num
      last_trx = Transaction.where(
        reference_number: ref_num, direction: 'response', status: %w[approved reversed]
      ).order(:id).last

      last_trx ? last_trx.amount : 0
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
    def build_de63 ctx, req, areq
      de63_h = {}
      cc_brand = ctx.cc_helper.brand


      if cc_brand == 'visa'
        de63_h['14'] = build_de63_14_visa(ctx)
        de63_h['VI'] = build_deVI_visa if ['capture', 'authorize', 'purchase', 'refund'].include? transaction_type
        de63_h['SD'] = build_de63_SD(ctx)
        de63_h['20'] = build_de63_visa_20(ctx) if transaction_type == 'authorize'
      elsif cc_brand == 'maestro' || cc_brand == 'master'
        de63_h['14'] = build_de63_14_master(ctx)
        de63_h['MC'] = '' if ['capture', 'authorize', 'refund'].include? transaction_type # we just tell FDMS that we want this in the response
        de63_h['SD'] = build_de63_SD(ctx)
      elsif cc_brand == 'amex'
        de63_h['14'] = build_de63_14_amex(ctx)
        de63_h['SD'] = build_de63_SD(ctx)
      else
        validation_error "unsupported cc_brand for link: #{cc_brand}"
      end

      de63_h['68'] = build_de63_68(ctx) if ['capture', 'authorize', 'purchase'].include? transaction_type
      de63_h['69'] = build_de63_69(ctx) unless ['capture', 'refund'].include? transaction_type

      # de63_h['EV'] = build_deEV if areq.emv_data.is_a?(Hash)
      de63_h['EV'] = build_deEV if areq.emv_data.present?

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

    def build_deEV
      rv = []
      de63_EV_packager.build(rv)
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

    def build_de63_14_master(_ctx)
      rv = []
      aci = transaction_type == 'adjustment'? 'I' : 'Y'

      # ACI AN1
      rv << aci    # The value of this from 0110 must be submitted in 0400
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

      cc_brand = ctx.cc_helper.brand

      rv['LN'] = fl(tacq_tid.to_i, 8) if ['maestro', 'master'].include?(cc_brand) # TID
      rv['TC'] = '700111100001000' # 400-1111-0000-1-000
      rv['OR'] = '1' if ['refund'].include?(transaction_type) # Online Refund Indicator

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

    def build_de63_visa_20(_ctx)
      rv = []

      # Folio Number AN12 Space filled; Reserved for future use.
      rv << fl(' ', 12)
      # Room Number AN6 Space filled; Reserved for future use.
      rv << fl(' ', 6)
      # Reference Number AN9 Space filled; Reserved for future use.
      rv << fl(' ', 9)
      # Program Indicator AN1 Space filled; Reserved for future use.
      rv << ' '
      # Arrival Date AN4 Space filled; Reserved for future use.
      rv << fl(' ', 4)
      # Departure Date AN4 Space filled; Reserved for future use.
      rv << fl(' ', 4)
      # Room Rate (Whole $ amount) AN12 Space filled; Reserved for future use.
      rv << fl(' ', 12)
      # Cardholder Name AN26 Space filled; Reserved for future use.
      rv << fl(' ', 26)
      # Duration N2 Length of Hotel Stay — Numeric characters only, right justified, zero filled
      rv << '00'
      # Filler AN1 Space filled; Reserved for future use.
      rv << ' '
      # Extra Charges AN6 Space filled; Reserved for future use.
      rv << fl(' ', 6)
      # Visa No Show AN1 Space filled; Reserved for future use.
      rv << ' '

      de63_visa_20_packager.build(rv)
    end

    def build_echoed_de63 ctx, req, oreq, oresp, total_amount
      # TODO: replacement amounts for partial reversals etc

      oreq_de63 = Girasol::VidanovaFdms::De63Tables.parse(oreq[63][5..-2])
      oresp_de63 = Girasol::VidanovaFdms::De63Tables.parse(oresp[63])

      oreq_de63["14"] = build_echoed_table_14(oreq_de63["14"], oresp_de63["14"], oreq[4], oresp[39], req[4], total_amount) if oresp_de63["14"] # get table 14 from response
      oreq_de63["VI"] = oresp_de63["VI"] if oresp_de63["VI"] && ['refund', 'capture'].include?(transaction_type) && ['visa'].include?(ctx.cc_brand) # get table VI from response
      oreq_de63["MC"] = oresp_de63["MC"] if oresp_de63["MC"] && ['capture'].include?(transaction_type) && ['master', 'maestro'].include?(ctx.cc_brand) # get table MC from response
      oreq_de63["EV"] = oresp_de63["EV"] if oresp_de63["EV"] && ['capture'].include?(transaction_type) # get table VI from response
      oreq_de63["IC"] = oresp_de63["IC"] if oresp_de63["IC"] && ['capture'].include?(transaction_type) && ['master', 'maestro'].include?(ctx.cc_brand)
      oreq_de63["70"] = build_echoed_table_70_for_capture(total_amount) if transaction_type == 'capture' and req[4] < total_amount

      # why did we do this? OR must be in reversal of refund.
      # oreq_de63['SD'] = build_echoed_de63_SD(ctx) # rebuild without Online Refund Indicator

      oreq_de63.delete('68')  if ['capture', 'technical_reversal', 'auto_reversal', 'void'].include?(transaction_type) || acq_transaction_type =~ /_rev/
      oreq_de63.delete('69')  if ['capture', 'technical_reversal', 'auto_reversal', 'void'].include?(transaction_type) || acq_transaction_type =~ /_rev/
      oreq_de63.delete('MC')  if ['technical_reversal', 'auto_reversal', 'void'].include?(transaction_type) || acq_transaction_type =~ /_rev/
      oreq_de63.delete('VI')  if ['technical_reversal', 'auto_reversal', 'void'].include?(transaction_type) || acq_transaction_type =~ /_rev/


      req[63] = "%raw:#{Girasol::VidanovaFdms::De63Tables.build(oreq_de63)}%"
      req.set_parsed(63, oreq_de63)

      ctx
    end

    def build_echoed_table_70_for_capture(total_amount)
      rv = []

      # Version AN2; Version 01
      rv << '01'
      # Original Auth Amount N12; This is the sum of the original authorization amount and any incremental requests.
      rv << fl(total_amount.to_i, 12)

      FixedField::Packager.new(Girasol::VidanovaFdms::De63TableDefs::T70_CAPTURE).build(rv)
    end

    def build_echoed_table_14 oreq_table_14, oresp_table_14, amount, acq_response_code, amount_req, total_amount
      # FIXME not only 00 but any approval
      return oreq_table_14 unless ['00', '10'].include?(acq_response_code)

      echoed_table_14 = oresp_table_14.present? ? oresp_table_14 : oreq_table_14

      return echoed_table_14 unless ['capture', 'technical_reversal', 'auto_reversal', 'void', 'adjustment'].include?(transaction_type) || acq_transaction_type =~ /_rev/

      first_auth_amount = fl(amount.to_i, 12)
      total_auth_amount = fl(total_amount.to_i, 12)

      if transaction_type == 'adjustment'
        echoed_table_14[0] = 'I' # incremental authorization flag
        brand = ctx.cc_helper.brand
        if brand == 'visa'
          first_auth_amount = fl(amount.to_i, 12)
          total_auth_amount = fl(total_amount.to_i, 12)
        else
          first_auth_amount = fl(0, 12)
          total_auth_amount = fl(0, 12)
        end
      end

      if transaction_type == 'capture' and ctx.cc_helper.brand == 'amex'
        echoed_table_14[0] = 'X'
        echoed_table_14[22..36] = oresp_table_14[1..15]

        return echoed_table_14
      end

      echoed_table_14[22..33] = first_auth_amount
      echoed_table_14[34..45] = total_auth_amount

      if echoed_table_14[0] == 'I' and ctx.cc_helper.brand == 'master'
        echoed_table_14[46..49] = fl(0, 4)
        echoed_table_14[50..58] = fl(0, 9)
      end

      return echoed_table_14
    end

    def build_echoed_de63_SD(ctx)
      rv = {}

      cc_brand = ctx.cc_helper.brand

      rv['LN'] = fl(tacq_tid.to_i, 8) if ['maestro', 'master'].include?(cc_brand) # TID
      rv['TC'] = '700111100001000' # 400-1111-0000-1-000

      Girasol::VidanovaFdms::De63TableSDPackager.build(rv)
    end

    def build_fld_55 ctx, areq
      return nil unless areq.emv_data.is_a?(Hash)

      emv_tags = []

      if ctx.cc_brand == 'master' || ctx.cc_brand == 'maestro'
        emv_tags = [ '82', '5F34', '95', '9A', '9C', '9F02', '9F03', '9F08', '9F09', '9F10', '9F1E', '9F26', '9F33', '9F34', '9F36', '9F37', '9F1A', '5F2A', '9F35', '84', '9F41', '9F27'] +
            [ '9F6E', '9F66', '9F7C', '9F53' ]
      elsif ctx.cc_brand == 'visa'
        emv_tags = [ '82', '5F34', '95', '9A', '9C', '9F02', '9F03', '9F08', '9F09', '9F10', '9F1E', '9F26', '9F33', '9F34', '9F36', '9F37', '9F1A', '5F2A', '9F35', '84', '9F41', '9F39'] +
          [ '9F6E', '9F66', '9F7C' ]
      elsif ctx.cc_brand == 'amex'
        emv_tags = ['5F28', '5F2A', '5F34', '82', '84', '95', '9A', '9B', '9C', '9F02', '9F03', '9F06', '9F07', '9F09', '9F10', '9F1A', '9F26', '9F27', '9F33', '9F34', '9F35', '9F36', '9F37']
      else
        raise "unhandled cc_brand #{ctx.cc_brand}"
      end

      # do not send empty tags
      data = areq.emv_data.slice(*emv_tags)
      data.delete_if { |k, v| v.empty? }

      Gateway::Helpers::EmvData.new(data).to_ber_tlv
    end

    def de63_14_packager
      brand = ctx.cc_helper.brand
      if brand == 'visa'
        @de63_14_packager ||= FixedField::Packager.new(Girasol::VidanovaFdms::De63TableDefs::T14_VISA)
      elsif brand == 'master' || brand == 'maestro'
        if transaction_type == 'adjustment'
          @de63_14_packager ||= FixedField::Packager.new(Girasol::VidanovaFdms::De63TableDefs::T14_MASTER_ADJUSTMENT)
        else
          @de63_14_packager ||= FixedField::Packager.new(Girasol::VidanovaFdms::De63TableDefs::T14_MASTER)
        end
      elsif brand == 'amex'
        @de63_14_packager ||= FixedField::Packager.new(Girasol::VidanovaFdms::De63TableDefs::T14_AMEX)
      else
        raise "unhandled brand: #{brand}"
      end
    end

    def de63_VI_packager
      @de63_VI_packager ||= FixedField::Packager.new(Girasol::VidanovaFdms::De63TableDefs::TVI )
    end

    def de63_EV_packager
      @de63_EV_packager ||= FixedField::Packager.new(Girasol::VidanovaFdms::De63TableDefs::TEV )
    end

    def de63_68_packager
      @de63_68_packager ||= FixedField::Packager.new(Girasol::VidanovaFdms::De63TableDefs::T68 )
    end

    def de63_69_packager
      @de63_69_packager ||= FixedField::Packager.new(Girasol::VidanovaFdms::De63TableDefs::T69, regexp: {b: '\w\W'})
    end

    def de63_visa_20_packager
      @de63_visa_20_packager ||= FixedField::Packager.new(Girasol::VidanovaFdms::De63TableDefs::T20_VISA)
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
        {mti: '0100', proccode: "00#{account_type_indicator}00", acqrefdata: '0'}
      elsif acq_trx_type == 'adjustment'
        {mti: '0100', proccode: "00#{account_type_indicator}00", acqrefdata: '0'}
      elsif acq_trx_type == 'purchase'
        {mti: '0100', proccode: "00#{account_type_indicator}00", acqrefdata: '1'}
      elsif acq_trx_type == 'capture'
        {mti: '0100', proccode: "00#{account_type_indicator}00", acqrefdata: '2'}
      elsif acq_trx_type == 'refund' || acq_trx_type == 'purchase_rev' || acq_trx_type == 'capture_rev'
        {mti: '0100', proccode: "20#{account_type_indicator}00", acqrefdata: '2'}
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
      '75'
    end

    def credit_debit
      acq_request.custom['credit_debit'] || 'unknown'
    end

    def account_type
      acq_request.custom['account_type'] || 'unknown'
    end

    def map_response_code resp
      rc = resp[39]

      if [ '00', '10', '11', '32', 'N2', 'N4', 'N6' ].include?(rc)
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


    ISSUER_DECLINED_RESPONSE_CODES = [ '05', '51', '54', '55' ]

    RESPONSE_CODES = {
      '00' => 'Approved',
      '01' => 'Referral',
      '03' => 'Invalid Merchant number or Subscriber doesn\'t exist or is inactive',
      '05' => 'Declined',
      '10' => 'Partial Approval',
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
