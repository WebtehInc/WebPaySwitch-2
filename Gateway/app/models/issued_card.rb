class IssuedCard

  attr_reader :track2, :pan, :expiration_date, :pin

  DEFAULT_EMV_DATA = {
    "5F34" => "01",
    "84" => "A0000000049999C000010560",
    "8F" => "04",
    "82" => "5800",
    "95" => "0000001000",
    "9A" => "100109",
    "9C" => "00",
    "9F36" => "0001",
    "9F37" => "D8B57618",
    "9F26" => "45B2B2B634ADB290",
    "9F27" => "80",
    "9F10" => "0D10A50003020800C75900000000000000FF",
    "9F34" => "410302",
    "9F33" => "E0F0C8",       # tvr?
    "9F02" => "000000023398", # amount trx
    "9F03" => "000000000000", # amount other
    "9F08" => "0000",
    "9F09" => "0000",
    "9F1E" => "3139343465663534",
    "9F1A" => "0191",
    "5F2A" => "0191",
    "9F35" => "22",
    "9F41" => "1234"
  }.freeze

  DEFAULT_EMV_CLESS_DATA = {
    "5F34" => "01",
    "95" => "0000000000",
    "9A" => "160908",
    "9C" => "00",
    "9F02" => "000000000011",
    "9F03" => "",
    "9F08" => "",
    "9F09" => "",
    "9F10" => "06011103A000000F0300000000000000000000D17A9F20",
    "9F1E" => "3139326638393138",
    "9F26" => "C4AAC7207D263DEB",
    "9F27" => "80",
    "9F33" => "606848",
    "9F34" => "3F0002",
    "9F35" => "22",
    "9F36" => "0024",
    "9F37" => "CD2B3B92",
    "9F41" => "00000054",
    "9F1A" => "0191",
    "5F2A" => "0191",
    "9F53" => "",
    "84" => "A0000000032010",
    "82" => "2000",
    "9F6E" => "20700000",
    "9F66" => "36204000",
    "9F7C" => ""
  }.freeze

  DEFAULT_EMV_DN_CLESS_DPAS_DATA = {
    "5F34" => "01",
    "95" => "0000008000",
    "9A" => "191118",
    "9C" => "00",
    "9F02" => "06000000000200950500000080009A031911189C0100820211008407A0000001523010",
    "9F03" => "",
    "9F06" => "07A0000001523010",
    "9F08" => "0001",
    "9F09" => "0200015F2A020191",
    "9F10" => "06011103A000000F0300000000000000000000D17A9F20",
    "9F1E" => "3139343435396664",
    "9F26" => "087EBDBAAF516D3C62",
    "9F27" => "0180",
    "9F33" => "03606808",
    "9F34" => "440302",
    "9F35" => "0122",
    "9F36" => "02001E",
    "9F37" => "CD2B3B92",
    "9F41" => "0400000875",
    "9F1A" => "0191",
    "5F2A" => "0191",
    "9F53" => "",
    "84" => "A0000001523010",
    "82" => "1100",
    "5F28" => "0840",
    "9B" => "0800",
    "9F07" => "FFC0",
    "9F6E" => "",
    "9F66" => "B7204000",
    "9F7C" => ""
  }.freeze

  DEFAULT_EMV_DN_CHIP_DPAS_DATA = {
    "5F34" => "01",
    "95" => "0000008000",
    "9A" => "191118",
    "9C" => "00",
    "9F02" => "000000003400",
    "9F03" => "000000000000",
    "9F06" => "A0000001523010",
    "9F08" => "0001",
    "9F09" => "0001",
    "9F10" => "0106A04C03000000",
    "9F1E" => "3139343435396664",
    "9F26" => "072C1663BAD7CF4D",
    "9F27" => "80",
    "9F33" => "60F8C8",
    "9F34" => "440302",
    "9F35" => "0122",
    "9F36" => "0077",
    "9F37" => "4A8313AC",
    "9F41" => "00000900",
    "9F1A" => "0191",
    "5F2A" => "0191",
    "9F53" => "52",
    "84" => "A0000001523010",
    "82" => "3900",
    "5F28" => "0840",
    "9B" => "E800",
    "9F07" => "FF00",
    "9F6E" => "",
    "9F66" => "B7204000",
    "9F7C" => ""
  }.freeze

  DEFAULT_EMV_MC_CLESS_DATA = {
    "5F34" => "00",
    "95" => "0400048000",
    "9A" => "160908",
    "9C" => "00",
    "9F02" => "000009999900",
    "9F03" => "",
    "9F08" => "0002",
    "9F09" => "0002",
    "9F10" => "0014A00003240000000000000000000000FF",
    "9F1E" => "3139326638393138",
    "9F26" => "40C390C6AAEACCD8",
    "9F27" => "80",
    "9F33" => "E06008",
    "9F34" => "420300",
    "9F35" => "22",
    "9F36" => "0018",
    "9F37" => "51A33155",
    "9F41" => "00000056",
    "9F1A" => "0191",
    "5F2A" => "0191",
    "9F53" => "52",
    "84" => "A0000000041010",
    "82" => "1980",
    "9F6E" => "08400000303000",
    "9F66" => "",
    "9F7C" => ""
  }.freeze

  DEFAULT_EMV_AMEX_DATA = {
    "5F34" => "00",
    "95" => "0800008000",
    "9A" => "161128",
    "9C" => "00",
    "9F02" => "000000000500",
    "9F03" => "000000000000",
    "9F08" => "0001",
    "9F09" => "0001",
    "9F10" => "06FF0103A08800",
    "9F1E" => "3139343465663534",
    "9F26" => "4E2132E9A27C0799",
    "9F27" => "80",
    "9F33" => "60B8C8",
    "9F34" => "5E0300",
    "9F35" => "22",
    "9F36" => "004A",
    "9F37" => "F70D1590",
    "9F41" => "00000099",
    "9F1A" => "0191",
    "5F2A" => "0191",
    "9F53" => "52",
    "84" => "A000000025010402",
    "82" => "3C00",
    "5F28" => "0191",
    "9B" => "E800",
    "9F06" => "A000000025010402",
    "9F07" => "FF00"
  }.freeze

  DEFAULT_EMV_AMEX_CLESS_DATA = {
    "5F34" => "00",
    "95" => "0000808000",
    "9A" => "161130",
    "9C" => "00",
    "9F02" => "000000003600",
    "9F03" => "",
    "9F08" => "0001",
    "9F09" => "0002",
    "9F10" => "06020203A60000",
    "9F1E" => "3139323732313565",
    "9F26" => "8BEDD0297A588A3B",
    "9F27" => "80",
    "9F33" => "602048",
    "9F34" => "3F0001",
    "9F35" => "2A",
    "9F36" => "001A",
    "9F37" => "00001108",
    "9F41" => "00000003",
    "9F1A" => "0191",
    "5F2A" => "0191",
    "9F53" => "",
    "84" => "A000000025010901",
    "82" => "1940",
    "5F28" => "0620",
    "9B" => "4000",
    "9F06" => "A000000025",
    "9F07" => "3D00",
    "9F6E" => "E8A04000",
    "9F66" => "",
    "9F7C" => ""
  }.freeze

  def initialize track2, options = {}
    options = options.dup

    @track2 = track2
    @pan = track2.split('=').first
    @cc_helper = CreditCard.new @pan
    @expiration_date = track2.split('=').last[0...4]

    @pin = options.delete(:pin)

    @set_emv_data = options.delete(:set_emv_data)
    # @override_emv_data = options.delete(:emv_data)
  end

  def attributes_for_transaction request, attrs
    amount = request[:amount] || 50_00

    # Setup defaults
    rv = {
      pan: pan,
      track2: track2,
      expiration_date: expiration_date
    }

    rv[:card_data_entry] = request[:card_data_entry] || 'emv'
    emv_data = nil
    if @set_emv_data
      emv_data = @set_emv_data
    elsif rv[:card_data_entry] == "emv_cless"
      if @cc_helper.brand == 'visa'
        emv_data = DEFAULT_EMV_CLESS_DATA
      elsif @cc_helper.brand == 'amex'
        emv_data = DEFAULT_EMV_AMEX_CLESS_DATA
      elsif @cc_helper.brand == 'diners'
        emv_data = DEFAULT_EMV_DN_CLESS_DPAS_DATA
      else
        emv_data = DEFAULT_EMV_MC_CLESS_DATA
      end
    elsif rv[:card_data_entry] == "emv"
      if @cc_helper.brand == 'amex'
        emv_data = DEFAULT_EMV_AMEX_DATA
      elsif @cc_helper.brand == 'diners'
        emv_data = DEFAULT_EMV_DN_CHIP_DPAS_DATA
      else
        emv_data = DEFAULT_EMV_DATA
      end
    end
    emv_data = emv_data.dup

    # Deduce cardholder authentication
    if rv[:card_data_entry] == 'e-commerce'
      rv[:cardholder_authentication] = request[:cardholder_authentication] || '3d-secure'
    elsif rv[:card_data_entry] == 'moto'
      rv[:cardholder_authentication] = request[:cardholder_authentication] || 'nocvm'
    elsif pin
      if rv[:card_data_entry] == 'emv'
        rv[:cardholder_authentication] = request[:cardholder_authentication] || 'offline pin'
      else
        rv[:cardholder_authentication] = request[:cardholder_authentication] || 'online pin'
      end
    else
      rv[:cardholder_authentication] = request[:cardholder_authentication] || 'signature'
    end

    # Setup online PIN
    if rv[:cardholder_authentication] == 'online pin' && !attrs[:pin_block]
      raise "card #{pan} does not support online PIN" unless pin
      terminal = Terminal.find_by_authenticity_token request[:authenticity_token]

      session_keys = terminal.refresh_session_keys!
      terminal.reload
      raise "expected a PIN key?!" unless terminal.key(:pin).value

      pin_block = Gateway::Helpers::MockCrypto.new.encode_pin(
        pan:     rv[:pan],
        pin:     pin,
        key:     ['tmk_test', terminal.terminal_parameters['pos_tmk'], session_keys[:pin_key_pos]].join(':')
      )

      rv.merge!(
        pin_block: pin_block,
        pin_block_format: 'ISO0',
        pos_entry_mode: '071'
      )
    else
      pos_entry_mode = rv[:cardholder_authentication] == 'online pin' ? '071' : '051'
      rv.merge!(
        pos_entry_mode: pos_entry_mode
      )
    end

    # Set EMV data
    if rv[:card_data_entry] =~ /emv/
      raise "card #{pan} does not support EMV" unless emv_data
      rv[:emv_data] = emv_data
    end

    # EMV data fixes for DCC
    if rv[:emv_data]
      dcc_t = Transaction[request[:dcc_rrn]] if request[:dcc_rrn] && request[:dcc_accepted_by_client]
      if dcc_t
        rv[:emv_data]['9F02'] = Gateway::Helpers::IsoUtil.force_length(dcc_t.acq_amount, 12)
        rv[:emv_data]['5F2A'] = dcc_t.acq_currency.to_s.rjust(4, "0")
      else
        rv[:emv_data]['9F02'] = Gateway::Helpers::IsoUtil.force_length(amount, 12)
        rv[:emv_data]['5F2A'] = request[:currency].to_s.rjust(4, "0")
      end
    end

    # set e-commerce data
    if rv[:card_data_entry] == 'e-commerce'
      rv[:pos_entry_mode] = nil
      rv[:cardholder_authentication] = request[:cardholder_authentication] || '3d-secure'

      rv[:cvv] = '789'

      rv[:ch_full_name] = 'Roko Maroko'
      rv[:ch_address] = 'An address 632b'
      rv[:ch_phone]   = '+385 90 123 4567'
      rv[:ch_city]    = 'Zagreb'
      rv[:ch_ip]      = '127.0.0.1'
      rv[:ch_country] = 'HR'

      if rv[:cardholder_authentication] =~ /3d-secure/
        three_ds2 = true if rv[:cardholder_authentication] == '3d-secure2'
        rv[:veres_status] = request[:veres_status] || 'Y'
        rv[:pares_status] = request[:pares_status] || 'Y'
        rv[:sca_exemption] = '01' if three_ds2

        if rv[:veres_status] == 'Y'
          rv[:xid] = 'XID45678910111214037'
          rv[:ds_xid] = 'DS_XID78910111214037' if three_ds2

          if rv[:pares_status] == 'Y'
            rv[:eci] = '01'
            rv[:cavv] = 'AAABBJg0VhI0VniQEjRWAAAAAAA='
          else
            rv[:eci] = '02'
          end
        end
      end

    end

    rv
  end

  def self.all
    db.map{|k, v| v}
  end

  def self.find_by_logid logid
    db[logid] || raise("unknown card with logid '#{logid}'")
  end

  def self.create logid, track2, options = {}
    warn "card with logid #{logid} already exists" if db[logid]
    db[logid] = new(track2, options)
  end


  private

  def self.db
    @@db ||= {}
  end

end

IssuedCard.create(:advt_1, '4761739001010119=22122011758928889')
IssuedCard.create(:MC_2xxx_1, '2223000010085147=19122010000000008040', pin: '1234', cless: true)
