module ClientApi::V10
  class UploadTrxLogs
    extend ClassFunctional
    include ValidationRaisable

    MASS_ASSIGNABLE_COLUMNS = [
      :batch_id, :systan, :masked_pan, :transaction_type, :amount, :currency, :offline,
      :status, :response_message, :pos_time
    ].
      map(&:to_s)


    def self.mock_object options = {}
      terminal = options.delete(:terminal)
      authenticity_token = options.delete(:authenticity_token) || terminal.try(:authenticity_token) || Terminal::TEST_AUTHENTICITY_TOKEN

      terminal_id = Terminal.find_by_authenticity_token(authenticity_token)&.id
      Transaction.create(terminal_id: terminal_id, batch_id: 10, systan: 12, transaction_type: 'authorize')

      {
        application_version: '1.0 Blue Penguin',
        authenticity_token: authenticity_token,
        batch_id: 10,
        systan: 12,
        masked_pan: '411111-xxx-xxx-1111',
        transaction_type: 'authorize',
        amount: 100_01,
        currency: 191,
        status: 'approved',
        response_message: 'APPROVED',
        pos_time: '2012-10-12 12:44:33',

        some_log_steps: [
          1, 2, 3, 4
        ],

        boolean: true,

        an_integer: 3,

        some_attributes: {
          '9f02' => '33'
        },

        random: SecureRandom.uuid,
      }
    end

    def self.call arg_request
      ApiHelper::Wrapper.call(self, arg_request){ |ctx| __call(ctx, arg_request)}
    end


    private

    def self.__call ctx, arg_request
      terminal = ApiHelper::TerminalFromAuthenticityToken[ctx, arg_request[:authenticity_token]]
      t_log_values = arg_request.except(:terminal, :authenticity_token, :random, :application_version)

      if t_log_values[:pos_time]
        begin
          t_log_values[:pos_time] = Date.parse(t_log_values[:pos_time])
        rescue ArgumentError => e
          validation_error("invalid :pos_time - #{e.message}")
        end
      end

      unless t_log_values[:offline].nil? || t_log_values[:offline] == true || t_log_values[:offline] == false
        validation_error(":offline must be a boolean")
      end

      in_columns = t_log_values.slice(*MASS_ASSIGNABLE_COLUMNS).merge({
        id: TransactionLog.next_pk,
        client_application_version_id: terminal.client_application_version.id,
        terminal_id: terminal.id,
        merchant_id: terminal.merchant_id
      }.stringify_keys)
      explicit_log = t_log_values.delete(:log) || {}
      in_log = t_log_values.except(*MASS_ASSIGNABLE_COLUMNS).merge(explicit_log)

      t = Transaction.
        where(terminal_id: terminal.id, batch_id: arg_request[:batch_id], systan: arg_request[:systan]).
        where(transaction_type: arg_request[:transaction_type]).
        last
      in_columns[:transaction_id] = t&.id

      TransactionLog.record(in_columns.merge(log: in_log))
      TransactionLog.async_flush_to_db

      rv = {
        status: 'approved',
        id: in_columns[:id]
      }

      ctx.response = rv
      ctx
    end

  end
end
