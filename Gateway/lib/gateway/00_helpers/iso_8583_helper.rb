module Gateway
  module Iso8583Helper
    def translate_pin options
      rv = AppCallback::RunAll[ctx, action: 'gateway/translate-pin', opts: options]

      cb_translate_pin_rvs = rv.env[:app_callbacks].filter{|cb| cb.dig(:request, 'action') == 'gateway/translate-pin'}
      cb_translate_pin_rv = cb_translate_pin_rvs.last

      cb_translate_pin_response = cb_translate_pin_rv[:response]

      if cb_translate_pin_response['status'] != 'approved'
        ctx.raise_validation_error! cb_translate_pin_response['message']

      elsif cb_translate_pin_response['translate_pin_rv'].present?
        return cb_translate_pin_response.dig('translate_pin_rv', 'pin_block')

      elsif cb_translate_pin_response['translate_pin_options'].present?
        __translate_pin(cb_translate_pin_response, options)

      else
        ctx.raise_validation_error! ResponseCode::RC_TECHNICAL_ERROR, append: 'translate-pin callback returned no result'

      end
    rescue Gateway::Crypto::ServerError => e
      if e.invalid_session_keys?
        ctx.raise_validation_error! ResponseCode::RC_INVALID_SESSION_PIN_KEY
      else
        raise(e)
      end
    end

    def api_call iso_request, options = {}
      iso_exchange = [iso_request]
      no_store = options.delete(:no_store)

      store_message :request, iso_request unless no_store

      trx_start = Time.now.to_f
      ctx[:api_call_sent] = true

      iso_response = Transporter::FaradayHttp[acquirer.links.get_url, body: iso_request.pack, timeout: options.delete(:timeout)]

      if InfoSwitch.env == :test
        $infoswitch_gw_request_count ||= 0; $infoswitch_gw_request_count += 1
        $infoswitch_gw_time_spent ||= 0.0; $infoswitch_gw_time_spent += Time.now.to_f - trx_start
        $infoswitch_gw_msgs ||= []; $infoswitch_gw_msgs << {request: iso_request, response: iso_response}
      end

      iso_response = Helpers::IsoMsg.new.unpack(iso_response[:body])
      iso_exchange << iso_response
      store_message :response, iso_response unless no_store

      iso_response
    ensure
      ctx.iso_exchanges << iso_exchange
    end

    def store_message label, iso_message
      raise ArgumentError.new('store_message requires a trx object!') unless trx
      if iso_message and !iso_message.empty?
        RawMessage.store_message label, trx, iso_message.to_json(without_parsed: true)
      end
    end

    def map_acq_response_code_to_acq_response_message rc
      if rc == 'XX'
        # last iso exchange (-1), response (1), field 40
        ctx.iso_exchanges.dig(-1, 1, 40)
      else
        acq_response_codes_map(rc) || 'Unknown response code'
      end
    end


    private

    def __translate_pin cb_translate_pin_response, options
      translate_pin_opts = {host: acquirer.links.get_crypto_host}.
        merge(cb_translate_pin_response['translate_pin_options'].symbolize_keys).
        merge(options).
        freeze

      incoming_key_spec = CryptoSpec[translate_pin_opts[:incoming_key]]
      outgoing_key_spec = CryptoSpec[translate_pin_opts[:outgoing_key]]

      if incoming_key_spec.interface == outgoing_key_spec.interface
        rv = crypto.translate_pin(translate_pin_opts)
      else
        incoming_internal_key = incoming_key_spec.internal_key_spec(:zpk)
        outgoing_internal_key = outgoing_key_spec.internal_key_spec(:zpk)

        ksn = crypto.string_to_ksn(trx.id)

        incoming_internal_key.dukpt_ksn = ksn
        outgoing_internal_key.dukpt_ksn = ksn

        internal_pin_block = crypto.translate_pin(
          translate_pin_opts.merge(outgoing_pin_format: 'ISO0', outgoing_key: incoming_internal_key.to_s))

        rv = crypto.translate_pin(
          translate_pin_opts.merge(incoming_pin_format: 'ISO0', incoming_key: outgoing_internal_key.to_s, incoming_pin_block: internal_pin_block))
      end

      rv
    end

  end
end
