module Gateway::CommonImplementations
  class GwXmlSim < Gateway::BaseGateway
    include Gateway::Iso8583Helper
    Gateway::Registry.gateways.add('GwXmlSim' => self)
    Gateway::Registry.dcc_providers.add('GwXmlSim' => self)

    include Gateway::Helpers

    alias_method :fl, :force_length

    ACQ_INSTITUTION_CODE = '12345678901'
    VOICE_REFERRAL_PHONE_NUMBER = "+385 1 2345 678"

    def prepare
      return ctx if transaction_type == 'prepare'

      if ctx.request[:card_data_entry] == 'e-commerce'
        acq_request.pos_entry_mode = '333' # whatever, it just needs to be asserted on
      end

      if ['dcc', 'authorize', 'purchase', 'refund'].include?(transaction_type)
        trx.data['fld43'] = fl(tacq_name.to_s, 23) + fl(tacq_city.to_s, 15) + fl(tacq_country.to_s, 2)
      end

      super

      validation_error!("No more Pies :-(") if acq_request.amount == 3141592

      ctx
    end

    def commit
      return ctx if transaction_type == 'prepare'
      acq_response.set(configure_terminal) and return ctx if transaction_type == 'configure-terminal'

      acq_response.set(acq_request)

      if transaction_type == 'dcc'
        acq_response.set dynamic_currency_conversion acq_request
      elsif ['authorize', 'purchase'].include? transaction_type
        acq_response.set authorize_or_purchase ctx, acq_request
      elsif transaction_type == 'adjustment'
        acq_response.set adjustment acq_request
      elsif transaction_type == 'capture'
        acq_response.set capture acq_request
      elsif ['refund', 'void'].include? transaction_type
        if new_business_date?
          acq_response.set refund acq_request
        else
          acq_response.set void acq_request
        end
      elsif ['technical_reversal', 'auto_reversal'].include? transaction_type
        acq_response.set technical_reversal acq_request
      else
        raise "unhandled scenario in #{self.class}#commit : #{transaction_type}"
      end

      ctx
    end

    def rollback
      return ctx if transaction_type == 'prepare'

      # testing checks, TREAT THEM AS UNIT TEST ASSERTIONS
      #
      # this logic is tricky, make sure you are aware of all aspects of
      #  * https://github.com/info-sig/InfoSwitch/issues/185 and
      #  * https://github.com/info-sig/InfoSwitch/issues/163
      #
      # before going deep into this
      orig_transaction_type = ctx.template_transaction.try(:transaction_type)
      raise "auto_reversal gateway rollback block should not have happened" if transaction_type == 'auto_reversal'
      raise "original trx should not be a #{orig_transaction_type}" if orig_transaction_type =~ /_reversal/

      if transaction_type =~ /_reversal/
        initiate_saf_autoreversal(ctx.template_transaction) if ctx.template_transaction
      else
        initiate_saf_autoreversal(ctx.trx)
      end

      ctx
    end

    def batch_upload tacq_s
      log = []
      return { status: 'approved' } if $__skip_batch_upload
      raw_message_count = RawMessage.count if InfoSwitch.env == :test

      # header 0500s, if they're approved we can assume the batch is closed
      first_0500_req  = build_0500 tacq_s, header: true
      first_0500_resp = api_call(first_0500_req, no_store: true)
      log << first_0500_req
      log << first_0500_resp
      # return { status: 'approved' } if first_0500_resp[39] == '00'

      # the header 0500 hasn't been approved, the batch upload of 0320s starts:
      tacq_s.settled_transactions_dataset.each do |t|
        saf_rv = SafUploader[t.id, :upload_0320] # test the SafUploader a bit...
        resp = saf_rv[:iso_response]

        log << "#{t.transaction_type.upcase.ljust(8)} (#{t.created_at.strftime("%Y-%m-%d %H:%M:%S")})\t t_id: #{t.id}\t t_PRRN: #{t.reference_number}\t t_ARRN: #{t.acq_reference_number}\t t_amount: #{t.amount} (#{t.currency})\t  #{t.card_data_entry.upcase}\t DE39: #{resp[39]}"
      end

      # batch footer 0500s, if they're not approved we should suspend processing:
      last_0500_req  = build_0500 tacq_s, trailer: true
      last_0500_resp = api_call(last_0500_req, no_store: true)
      log << last_0500_req
      log << last_0500_resp

      if InfoSwitch.env == :test
        binding.pry if RawMessage.count != raw_message_count
      end

      return { status: 'approved' } if last_0500_resp[39] == '00'

      return { status: 'declined' }
    ensure
      InfoSwitch.log.info log
    end

    def self.mock_0110
      <<-XML
    <isomsg direction="outgoing">
      <!-- org.jpos.iso.packager.XMLPackager -->
      <header>6000000000</header>
      <field id="0" value="0110"/>
      <field id="2" value="411111********1111"/>
      <field id="3" value="000000"/>
      <field id="4" value="000000010001"/>
      <field id="7" value="0624153822"/>
      <field id="11" value="000023"/>
      <field id="12" value="153822"/>
      <field id="13" value="0624"/>
      <field id="14" value="1707"/>
      <field id="22" value="022"/>
      <field id="24" value="003"/>
      <field id="25" value="00"/>
      <field id="32" value="12345678901"/>
      <field id="35" value="411111********1111=1707******8341800000"/>
      <field id="37" value="200309"/>
      <field id="38" value="958401"/>
      <field id="39" value="00"/>
      <field id="41" value="4874844 "/>
      <field id="42" value="47847487438734 "/>
      <field id="43" value="Roko Shop              Michigang      US"/>
      <field id="44" value="ABCDEF"/>
      <field id="48" value="5F340101840CA0000000049999C0000105608F010482025800950500000010009A031001099C01009F360200019F3704D8B576189F260845B2B2B634ADB2909F2701809F10120D10A50003020800C75900000000000000FF9F34034103029F3303E0F0C89F02060000000100019F03060000000000009F080200009F090200009F1E0831393434656635349F1A0201915F2A0208409F3501229F410212348A0230309100"/>
      <field id="49" value="840"/>
    </isomsg>
      XML
    end

    private

    def configure_terminal
      req = IsoMsg.new
      req.header = '6000000000'
      req.mti    = '0800'

      req[11] = acquirer.get_new_systan                       # acquirer systan
      req[32] = ACQ_INSTITUTION_CODE
      req[41] = tacq.tid                         # TID
      req[42] = tacq.mid                         # MID
      req[43] = fl(tacq_name.to_s, 23) + fl(tacq_city.to_s, 15) + fl(tacq_country.to_s, 2) # Merchant name & location
      req[44] = ctx.request[:profile]

      # go online
      resp = api_call req, no_store: true
      rv = AcqResponse.new

      rv.systan = resp[11]
      rv.acq_response_code = resp[39]
      rv.acq_response_message = map_acq_response_code_to_acq_response_message resp[39]
      rv.response_code = map_response_code resp
      rv.input_timeout = 90
      rv.fadeout_timeout = 30

      # mock session keys from host response
      rv[:session_keys] = {
        mac_key: 'mock mac key',
        mac_key_kcv: 'mock mac key kcv',
        pin_key: 'mock pin key',
        pin_key_kcv: 'mock pin key kcv',
        data_key: 'mock data key',
        data_key_kcv: 'mock data key kcv',
      }

      rv
    end

    def build_0500 tacq_s, options = {}
      req = IsoMsg.new
      req.header = '6000000000'
      req.mti    = '0500'
      req.acquirer = acquirer_logid

      if options[:header]
        req[3] = '920000'
      elsif options[:trailer]
        req[3] = '960000'
      else
        raise "not a header & not a trailer record, what is it?"
      end

      req[11] = acquirer.get_new_systan          # acquirer systan
      req[41] = tacq_tid                 # TID
      req[42] = tacq_mid                 # MID
      req[60] = fl(tacq_s.batch_id.to_i, 6)

      # credit/debit here is unreversed approved trxs, debit or credit:
      #
      # String fld63 = StringUtil.padLeft(String.valueOf(batchHeader.debitcount), '0', 3)
      # + StringUtil.padLeft(String.valueOf(batchHeader.debitamount), '0', 12)
      # + StringUtil.padLeft(String.valueOf(batchHeader.creditcount), '0', 3)
      # + StringUtil.padLeft(String.valueOf(batchHeader.creditamount), '0', 12)
      # + StringUtil.padLeft("", '0', 90);

      # <TerminalAcquirerSettlement @values={:id=>301, :merchant_id=>nil, :acquirer_id=>540, :terminal_id=>307, :terminal_acquiring_account_id=>659,
      # :status=>"in-progress", :batch_id=>1, :authorize_amount=>19001, :authorize_count=>2,
      # :purchase_amount=>10001, :purchase_count=>1, :capture_amount=>0, :capture_count=>0,
      # :void_amount=>0, :void_count=>0, :refund_amount=>0, :refund_count=>0, :created_at=>2018-06-18 12:18:27 +0200, :updated_at=>2018-06-18 12:18:27 +0200, :acq_batch_id=>1}>

      # TODO: extract?
      req[63] = [
        fl(tacq_s.capture_count  + tacq_s.purchase_count  - tacq_s.capture_rev_count  - tacq_s.purchase_rev_count, 3),
        fl(tacq_s.capture_amount + tacq_s.purchase_amount - tacq_s.capture_rev_amount - tacq_s.purchase_rev_amount, 12),
        fl(tacq_s.refund_count  - tacq_s.refund_rev_count, 3),
        fl(tacq_s.refund_amount - tacq_s.refund_rev_amount, 12)
      ].join

      req
    end

    def upload_0320 t, options = {}
      req = IsoMsg.new
      req.header = '6000000000'
      req.mti    = '0320'
      req.acquirer = acquirer_logid

      oreq = RawMessage.retrieve_last_iso_message(t, :request) || binding.pry
      # oresp = fetch_message(t, :response)
      sd = t.decrypted_sensitive_data

      req[2] = sd[:pan] || binding.pry
      req[3] = oreq[3] || binding.pry
      req[4] = t.acq_amount
      req[11] = acquirer.get_new_systan
      req[14] = t.expiration_date
      req[22] = oreq[22]
      req[25] = oreq[25]
      req[32] = oreq[32]
      req[37] = t.acq_reference_number
      req[38] = t.approval_code
      req[41] = t.acq_tid
      req[42] = t.acq_mid
      req[48] = oreq[48] if oreq[48]
      req[49] = t.acq_currency
      req[60] = [
        oreq.mti,
        fl(oreq[11].to_i, 6),
        fl(0, 12)
      ].join
      req[61] = fl(t.tacq_batch_id.to_i, 6)
      req[62] = t.systan

      resp = api_call(req, no_store: true)

      resp

      {
        status: resp[39] == '00' ? 'approved' : 'declined',
        saf_history: req.slice(0, 11, 37, 38).merge(resp.slice(39)),
        iso_response: resp
      }
    end

    def authorize_or_purchase ctx, areq
      req = IsoMsg.new
      req.header = '6000000000'
      req.mti    = '0100'
      req.acquirer = acquirer_logid

      if areq.pin_block
        outgoing_pin_block = translate_pin({
          incoming_pan: areq.pan,
          incoming_pin_block: areq.pin_block,

          outgoing_key: ctx.acquirer.pin_key_label,
          outgoing_pin_format: "ISO0",
        }).upcase

        # success is that it doesn't break :P
      end

      dcc_attributes = nil
      if areq.dcc_transaction
        dcc_attributes = areq.dcc_transaction.acq_response_custom_attributes['dcc']
      end

      req[2] = areq.pan                  # PAN
      ctx.filter_pan req[2]
      req[3] = '000000'                          # processing code
      req[4] = areq.amount               # trx amount
      req[7] = Time.now.strftime("%m%d%H%M%S")   # transmission date & time
      req[11] = acquirer.get_new_systan                       # acquirer systan
      req[12] = to_date(areq.created_at).strftime("%H%M%S") # transaction time (for refunds matching)
      req[13] = to_date(areq.created_at).strftime("%m%d")   # transaction date (for refunds matching)
      req[14] = areq.expiration_date     # expiration date, MMYY
      req[22] = '022'                            # point of service entry mode
      req[24] = '003'                            # function code
      req[25] = '00'                             # point of service condition code
      req[32] = ACQ_INSTITUTION_CODE
      req[35] = areq.track2              # track 2
      ctx.filter_track2 req[35]
      req[37] = areq.reference_number    # reference number
      req[41] = tacq_tid                 # TID
      req[42] = tacq_mid                 # MID
      req[43] = trx.data['fld43'] # Merchant name & location
      raise "Something went wrong, field 43 is blank" unless req[43] # grab some wierd edge cases
      req[44] = 'ABCDEF'
      req[48] = EmvData.new(areq.emv_data).to_ber_tlv # TODO
      req[49] = areq.currency            # trx currency code
      req[52] = "%raw:#{outgoing_pin_block}%" if outgoing_pin_block
      ctx.filter_other outgoing_pin_block
      req[55] = dcc_attributes['amount'].to_s + "/" + dcc_attributes['rate'].to_s if dcc_attributes

      # go online
      raise "Wiiii :-D" if areq.amount == 983647
      resp = api_call req

      rv = AcqResponse.new

      # areq.emv_data needs to be not-null here
      rv.emv_data = areq.emv_data.dup

      # our automatic test cards need to have 91 tag for assertions, otherwise it's best not
      # to send anything
      if areq.emv_data.any?
        if InfoSwitch.env == :test
          rv.emv_data.merge!("8A" => to_hex(resp[39]), "91" => "1DDC88F25707119B3030")
        else
          rv.emv_data.merge!("8A" => to_hex(resp[39]), "91" => "")
        end
      end

      rv.systan = resp[11]
      rv.reference_number = resp[37].to_s.strip
      rv.approval_code = resp[38] unless trx.offline
      if InfoSwitch.env == :test && !trx.offline
        rv.approval_code = TestableSecureRandom.rand(10**6)
        rv.systan = TestableSecureRandom.rand(10**6)
      end
      rv.acq_response_code = resp[39]
      rv.acq_response_message = map_acq_response_code_to_acq_response_message resp[39]

      custom = ctx.request[:custom] || {}
      rv.acq_response_message = custom['acq_response_message'] if custom['acq_response_message']
      rv.acq_response_message = from_hex(custom['hex_acq_response_message']) if custom['hex_acq_response_message']

      rv.response_code = map_response_code resp
      rv.voice_referral_phone_no = VOICE_REFERRAL_PHONE_NUMBER

      rv.emv_data['8A'] = "3035" if rv.emv_data['8A'] == '3030' and rv.response_code.status != 'approved'

      rv.custom_attributes ||= {}
      rv.custom_attributes['foo'] = 'boo'
      rv.input_timeout = 90
      rv.fadeout_timeout = 30

      # mock underpaid
      if areq.amount == 45001
        rv.authorized_amount = 35001
        rv.custom_attributes['request_amount'] = areq.amount
      end

      rv
    end

    def dynamic_currency_conversion areq
      # mock response, todo
      resp = {}
      resp[39] = '00'

      rv = AcqResponse.new

      billing_currency = 840

      # simulate different billing currencies
      if areq.amount.to_s[0...2] == '36' && areq.amount.to_s.length == 5 ||
        areq.amount.to_s[0...3] == '336' && areq.amount.to_s.length == 6
        billing_currency = areq.amount.to_s[-3..-1].to_i
      end

      begin
        if billing_currency > 0
          exchange = ExchangeRate.calculate 'hnb', areq.amount.round, areq.currency, billing_currency

          rv.acq_currency = billing_currency
          rv.acq_amount = exchange[:amount]
          # https://github.com/info-sig/InfoSwitch/issues/452
          # we multiply the exchange rate by 100 because we want it to not match acq amount,
          # this is because we want the actual difference between amounts to be the real thing
          rv.exchange_rate = exchange[:rate]*100
          rv.exchange_margin = (areq.amount*0.05).to_i
          rv.response_code = ResponseCode::RC_APPROVED

          # see if we can send things here and accept them in the purchase request
          rv.custom_attributes ||= {}
          rv.custom_attributes['dcc'] = exchange
        else
          resp[39] = '05'
          rv.response_code = ResponseCode::RC_DCC_CARD_NOT_ELIGIBLE
        end
      rescue ExchangeRate::UnsupportedCurrencyConversion
        resp[39] = '05'
        rv.response_code = ResponseCode::RC_DCC_UNSUPPORTED_CONVERSION
      end
      rv.dcc_provider = 'GwXmlSim'

      rv.systan = rand(10**4)
      rv.reference_number = rand(10**6)
      rv.approval_code = rand(10**4)

      rv.acq_response_code = resp[39]
      rv.acq_response_message = map_acq_response_code_to_acq_response_message resp[39]
      rv.response_code ||= map_response_code resp

      rv
    end

    def capture areq
      req = IsoMsg.new
      req.header = '6000000000'
      req.mti    = '0220'
      req.acquirer = acquirer_logid

      req[2] = areq.pan                  # PAN
      ctx.filter_pan req[2]
      req[3] = '000000'                          # processing code
      req[4] = areq.amount               # trx amount
      req[7] = Time.now.strftime("%m%d%H%M%S")   # transmission date & time
      req[11] = acquirer.get_new_systan                       # acquirer systan
      req[12] = to_date(areq.created_at).strftime("%H%M%S") # transaction time (for refunds matching)
      req[13] = to_date(areq.created_at).strftime("%m%d")   # transaction date (for refunds matching)
      req[14] = areq.expiration_date     # expiration date, MMYY
      req[22] = '022'                            # point of service entry mode
      req[24] = '003'                            # function code
      req[25] = '00'                             # point of service condition code
      req[32] = ACQ_INSTITUTION_CODE
      req[35] = areq.track2              # track 2
      ctx.filter_track2 req[35]
      req[37] = oreq[37]                 # reference number
      req[41] = tacq_tid                 # TID
      req[42] = tacq_mid                 # MID
      req[43] = trx.data['fld43'] # Merchant name & location
      raise "Something went wrong, field 43 is blank" unless req[43] # grab some wierd edge cases
      req[44] = 'ABCDEF'
      req[49] = areq.currency            # trx currency code
      req[90] = build_original_data_elements oreq

      # go online
      resp = api_call req

      rv = AcqResponse.new

      rv.systan = resp[11]
      rv.reference_number = resp[37].to_s.strip
      rv.approval_code = resp[38] unless trx.offline
      rv.acq_response_code = resp[39]
      rv.acq_response_message = map_acq_response_code_to_acq_response_message resp[39]
      rv.response_code = map_response_code resp
      rv.input_timeout = 90
      rv.fadeout_timeout = 30

      rv
    end

    def adjustment areq
      req = IsoMsg.new
      req.header = '6000000000'
      req.mti    = '0220'
      req.acquirer = acquirer_logid

      req[2] = areq.pan                  # PAN
      ctx.filter_pan req[2]
      req[3] = '000000'                          # processing code
      req[4] = areq.amount               # trx amount
      req[7] = Time.now.strftime("%m%d%H%M%S")   # transmission date & time
      req[11] = acquirer.get_new_systan                       # acquirer systan
      req[12] = to_date(areq.created_at).strftime("%H%M%S") # transaction time (for refunds matching)
      req[13] = to_date(areq.created_at).strftime("%m%d")   # transaction date (for refunds matching)
      req[14] = areq.expiration_date     # expiration date, MMYY
      req[22] = '022'                            # point of service entry mode
      req[24] = '003'                            # function code
      req[25] = '00'                             # point of service condition code
      req[32] = ACQ_INSTITUTION_CODE
      req[35] = areq.track2              # track 2
      ctx.filter_track2 req[35]
      req[37] = oreq[37]                 # reference number
      req[41] = tacq_tid                 # TID
      req[42] = tacq_mid                 # MID
      req[43] = trx.data['fld43'] # Merchant name & location
      raise "Something went wrong, field 43 is blank" unless req[43] # grab some wierd edge cases
      req[44] = 'ABCDEF'
      req[49] = areq.currency            # trx currency code
      req[90] = build_original_data_elements oreq

      # go online
      resp = api_call req

      rv = AcqResponse.new

      rv.systan = resp[11]
      rv.reference_number = resp[37].to_s.strip
      rv.approval_code = resp[38] unless trx.offline
      rv.acq_response_code = resp[39]
      rv.acq_response_message = map_acq_response_code_to_acq_response_message resp[39]
      rv.response_code = map_response_code resp
      rv.input_timeout = 90
      rv.fadeout_timeout = 30

      rv
    end

    def void areq
      req = IsoMsg.new
      req.header = '6000000000'
      req.mti    = '0420'
      req.acquirer = acquirer_logid

      req[2] = areq.pan                  # PAN
      ctx.filter_pan req[2]
      req[3] = '000000'                          # processing code
      req[4] = areq.amount               # trx amount
      req[7] = Time.now.strftime("%m%d%H%M%S")   # transmission date & time
      req[11] = acquirer.get_new_systan                       # acquirer systan
      req[12] = to_date(areq.created_at).strftime("%H%M%S") # transaction time (for refunds matching)
      req[13] = to_date(areq.created_at).strftime("%m%d")   # transaction date (for refunds matching)
      req[14] = areq.expiration_date     # expiration date, MMYY
      req[22] = '022'                            # point of service entry mode
      req[24] = '003'                            # function code
      req[25] = '00'                             # point of service condition code
      req[32] = ACQ_INSTITUTION_CODE
      req[35] = areq.track2              # track 2
      ctx.filter_track2 req[35]
      req[37] = oreq[37]                 # reference number
      req[41] = tacq_tid                 # TID
      req[42] = tacq_mid                 # MID
      req[43] = trx.data['fld43'] # Merchant name & location
      raise "Something went wrong, field 43 is blank" unless req[43] # grab some wierd edge cases
      req[44] = 'ABCDEF'
      req[48] = EmvData.new(areq.emv_data).to_ber_tlv # TODO
      req[49] = areq.currency            # trx currency code
      req[90] = build_original_data_elements oreq

      # go online
      resp = api_call req

      rv = AcqResponse.new

      if areq.pan
        rv.emv_data = EmvData.from_ber_tlv(resp[48] || '').merge("8A" => to_hex(resp[39]), "91" => "1DDC88F25707119B3030") # TODO!
      end

      rv.systan = resp[11]
      rv.reference_number = resp[37].to_s.strip
      rv.approval_code = resp[38] unless trx.offline
      rv.acq_response_code = resp[39]
      rv.acq_response_message = map_acq_response_code_to_acq_response_message resp[39]
      rv.response_code = map_response_code resp
      rv.input_timeout = 90
      rv.fadeout_timeout = 30

      rv
    end

    def refund areq
      req = IsoMsg.new
      req.header = '6000000000'
      req.mti    = '0220'
      req.acquirer = acquirer_logid

      req[2] = areq.pan                  # PAN
      ctx.filter_pan req[2]
      req[3] = '000000'                          # processing code
      req[4] = areq.amount               # trx amount
      req[7] = Time.now.strftime("%m%d%H%M%S")   # transmission date & time
      req[11] = acquirer.get_new_systan                       # acquirer systan
      req[12] = to_date(areq.created_at).strftime("%H%M%S") # transaction time (for refunds matching)
      req[13] = to_date(areq.created_at).strftime("%m%d")   # transaction date (for refunds matching)
      req[14] = areq.expiration_date     # expiration date, MMYY
      req[22] = '022'                            # point of service entry mode
      req[24] = '003'                            # function code
      req[25] = '00'                             # point of service condition code
      req[32] = ACQ_INSTITUTION_CODE
      req[35] = areq.track2              # track 2
      ctx.filter_track2 req[35]
      req[37] = oreq[37]                 # reference number
      req[41] = tacq_tid                 # TID
      req[42] = tacq_mid                 # MID
      req[43] = trx.data['fld43'] # Merchant name & location
      raise "Something went wrong, field 43 is blank" unless req[43] # grab some wierd edge cases
      req[44] = 'ABCDEF'
      req[48] = EmvData.new(areq.emv_data).to_ber_tlv # TODO
      req[49] = areq.currency            # trx currency code
      req[90] = build_original_data_elements oreq

      # go online
      resp = api_call req

      rv = AcqResponse.new

      if areq.pan
        rv.emv_data = EmvData.from_ber_tlv(resp[48] || '').merge("8A" => to_hex(resp[39]), "91" => "1DDC88F25707119B3030") # TODO!
      end

      rv.systan = resp[11]
      rv.reference_number = resp[37].to_s.strip
      rv.approval_code = resp[38] unless trx.offline
      rv.acq_response_code = resp[39]
      rv.acq_response_message = map_acq_response_code_to_acq_response_message resp[39]
      rv.response_code = map_response_code resp
      rv.input_timeout = 90
      rv.fadeout_timeout = 30

      rv
    end

    def technical_reversal areq
      req = IsoMsg.new
      req.header = '6000000000'
      req.mti    = '0420'
      req.mti[3] = 1 if areq.retry
      req.acquirer = acquirer_logid

      req[2] = oreq[2]                           # PAN
      ctx.filter_pan req[2]
      req[3] = '000000'                          # processing code
      req[4] = ot.acq_amount                     # trx amount
      req[7] = Time.now.strftime("%m%d%H%M%S")   # transmission date & time
      req[11] = acquirer.get_new_systan                       # acquirer systan
      req[12] = to_date(areq.created_at).strftime("%H%M%S") # transaction time (for refunds matching)
      req[13] = to_date(areq.created_at).strftime("%m%d")   # transaction date (for refunds matching)
      req[14] = ot.expiration_date               # expiration date, MMYY
      req[22] = '022'                            # point of service entry mode
      req[24] = '003'                            # function code
      req[25] = '00'                             # point of service condition code
      req[32] = ACQ_INSTITUTION_CODE
      req[35] = oreq[35]                         # track 2
      ctx.filter_track2 req[35]
      req[37] = oreq[37]                         # reference number
      req[41] = ot.tid                           # TID
      req[42] = ot.mid                           # MID
      req[43] = ot.data['fld43'] # Merchant name & location
      raise "Something went wrong, field 43 is blank" unless req[43] # grab some wierd edge cases
      req[44] = oreq[44]
      raise "Something went wrong, field 44 is blank" unless req[44] # grab some wierd edge cases
      req[49] = ot.currency                      # trx currency code
      req[90] = build_original_data_elements oreq

      # go online
      resp = api_call req

      rv = AcqResponse.new

      rv.systan = resp[11]
      rv.reference_number = resp[37].to_s.strip
      rv.approval_code = resp[38] unless trx.offline
      rv.acq_response_code = resp[39]
      rv.acq_response_message = map_acq_response_code_to_acq_response_message resp[39]

      rv.response_code = map_response_code resp
      rv.input_timeout = 90
      rv.fadeout_timeout = 30

      rv
    end

    def api_call *args, &block
      raise ClientApi::V10::TestException.new("Wiiiiii ;-)") if $TEST_EXCEPTION_BEFORE_API_CALL
      super *args, &block
    end

    def map_response_code resp
      rc = resp[39]

      custom = ctx.request[:custom] || {}
      if custom['decline_response_code']
        return "ResponseCode::#{custom['decline_response_code']}".constantize
      end

      if ( ctx.transaction_type == 'purchase' or ctx.transaction_type == 'authorize' ) and
        !ctx.acq_request.offline and !ctx.acq_request.voice_referral_rrn

        case ctx.acq_request.amount
          when 70_50
            return ResponseCode::RC_DECLINED
          when 70_51
            return ResponseCode::RC_MAXIMUM_NUMBER_OF_TIMES_USED
          when 70_52
            return ResponseCode::RC_INCORRECT_PIN
          when 70_53
            return ResponseCode::RC_VOICE_REFERRAL
          when 70_54
            return ResponseCode::RC_ISSUER_DECLINED
          when 71_05
            return ResponseCode::RC_ISSUER_DO_NOT_HONOR
          when 71_51
            return ResponseCode::RC_ISSUER_INSUFFICIENT_FUNDS
          when 71_54
            return ResponseCode::RC_ISSUER_EXPIRED_CARD
          when 71_61
            return ResponseCode::RC_ISSUER_EXCEEDS_AMOUNT_WITHDRAW_LIMIT
          when 71_70
            return ResponseCode::RC_ISSUER_REQUIRE_SINGLE_TAP_PIN

        end
      end

      if rc == '00'
        ResponseCode::RC_APPROVED
      elsif [ 'XX' ].include?(rc)
        ResponseCode::RC_GATEWAY_ERROR
      else
        ResponseCode::RC_DECLINED
      end
    end

    def acq_response_codes_map rc
      "Mapped RC: #{rc}"
    end

    def build_original_data_elements areq
      areq.mti + fl(areq[11].to_i, 6) + areq[12] + areq[13] + areq[32] + "0"*11
    end

  end

  # just for testing
  class GwXmlSim2 < GwXmlSim
    Gateway::Registry.gateways.add('GwXmlSim2' => self)
    Gateway::Registry.dcc_providers.add('GwXmlSim2' => self)
  end

end
