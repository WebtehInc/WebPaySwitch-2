module Girasol::PosMessageEncryption
  class Callbacks
    extend ClassFunctional
    extend AppCallback::Helpers
    extend Gateway::Helpers::IsoUtil

    include ValidationRaisable
    include Gateway::Helpers::IsoUtil

    AppCallback.registry.add('Girasol::PosSensitiveDataEncryption' => self)

    SENSITIVE_DATA_FIELDS = [:cvv, :pan, :track2, :expiration_date]

    def self.mock_authorize_or_purchase options = {}
      sensitive_data = options.delete(:sensitive_data)

      rv = ClientApi::V10::AuthorizeOrPurchase.mock_object(options)
      terminal = Terminal.find_by_authenticity_token(rv[:authenticity_token])
      terminal.refresh_session_keys! if terminal.terminal_keys.count <= 1
      return rv if options.delete(:no_sensitive_data)

      rv_sensitive_data = rv.slice(*SENSITIVE_DATA_FIELDS)
      rv = rv.except(*SENSITIVE_DATA_FIELDS)

      if sensitive_data
        rv = rv.except(:cvv, :pan, :track2, :expiration_date)
        rv.merge!(sensitive_data: sensitive_data[:d])
        terminal.key(:data).update(value: sensitive_data[:key])
      else
        crypto = Gateway::Crypto.new
        # encrypt & prefix:
        sensitive_data = crypto.encrypt(rv_sensitive_data.to_json, key: terminal.key(:data).value, iv: '0000000000000000')

        # add elements to the mock request
        rv.merge!(sensitive_data: "girasol-pos://#{sensitive_data}")
        rv.merge!(hidden_sensitive_data: rv_sensitive_data)
      end

      rv.merge!(terminal: terminal)

      rv
    end

    def self.call callback_request
      case callback_request[:action]
        when %r{((?<=client-api/v10/)(.\S*)(?=/after-base-init))}
          return new.after_base_init(callback_request)
        when %r{((?<=client-api/v10/)(.\S*)(?=/ensure))}
          return new.on_ensure(callback_request)
        else
          return false
      end
    end

    def after_base_init cb_request
      ctx = cb_request.ctx
      ctx.terminal = ctx.request[:terminal]

      return if SENSITIVE_DATA_FIELDS.map { |field| ctx.request.key?(field) }.any?

      sensitive_data_json = decrypt_sensitive_data(ctx.request[:sensitive_data], ctx.terminal)
      sensitive_data = JSON.parse(sensitive_data_json).with_indifferent_access

      request = ctx.request

      request[:track2] = sensitive_data[:track2]
      request[:pan]    = sensitive_data[:pan]
      request[:expiration_date] = sensitive_data[:expiration_date]

      AppCallback::Response.factory(ctx, status: 'approved')
    end

    def on_ensure cb_request
      ctx = cb_request.ctx
      ctx.terminal = ctx.request[:terminal]

      request = ctx.request
      sensitive_data = request.slice(*SENSITIVE_DATA_FIELDS)
      request.except!(*SENSITIVE_DATA_FIELDS)

      encrypted_sensitive_data = encrypt_sensitive_data(sensitive_data.to_json, ctx.terminal)
      request[:sensitive_data] = "girasol-pos://#{encrypted_sensitive_data}"

      AppCallback::Response.factory(ctx, status: 'approved')
    end

    private

    def encrypt_sensitive_data data_to_encrypt, terminal
      crypto.encrypt(data_to_encrypt, key: terminal.key(:data).value, iv: '0000000000000000')
    end

    def decrypt_sensitive_data data_to_decrypt, terminal
      data_to_decrypt_message = data_to_decrypt.split("://").last
      crypto.decrypt(data_to_decrypt_message, key: terminal.key(:data).value, iv: '0000000000000000')
    end

    def crypto
      @crypto ||= Gateway::Crypto.new
    end
  end
end
