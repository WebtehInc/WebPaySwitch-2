module ClientApi::V10

  class ClientApi::V10::CloseDay < ClientApi::V10::Base

    # ClientApi::V10::CloseDay.test

    class Request < ClientApi::V10::Base::Request
      attribute? :batch_id, Types::Coercible::Integer

      attribute? :authorize_amount, Types::Coercible::Integer
      attribute? :authorize_count, Types::Coercible::Integer
      attribute? :purchase_amount, Types::Coercible::Integer
      attribute? :purchase_count, Types::Coercible::Integer
      attribute? :capture_amount, Types::Coercible::Integer
      attribute? :capture_count, Types::Coercible::Integer
      attribute? :void_amount, Types::Coercible::Integer
      attribute? :void_count, Types::Coercible::Integer
      attribute? :refund_amount, Types::Coercible::Integer
      attribute? :refund_count, Types::Coercible::Integer
      attribute? :direct_payment_amount, Types::Coercible::Integer
      attribute? :direct_payment_count, Types::Coercible::Integer
    end

    delegate :settle!,
      to: :terminal, prefix: true


    def self.mock_object
      t = Terminal.find_by_authenticity_token Terminal::TEST_AUTHENTICITY_TOKEN

      mock = {
        authenticity_token: t.authenticity_token,
        terminal: t,
        application_version: '1.0 Blue Penguin',
        random: SecureRandom.base64,
        batch_id: t.batch_id
      }.with_indifferent_access

      mock.merge! Transaction.build_settlement_totals(t.transactions_dataset.where(batch_id: t.batch_id))

      mock
    end

    def commit
      super
      terminal_totals = {
        batch_id: request[:batch_id],
        authorize_amount: request[:authorize_amount],
        authorize_count: request[:authorize_count],
        purchase_amount: request[:purchase_amount],
        purchase_count: request[:purchase_count],
        capture_amount: request[:capture_amount],
        capture_count: request[:capture_count],
        void_amount: request[:void_amount],
        void_count: request[:void_count],
        refund_amount: request[:refund_amount],
        refund_count: request[:refund_count],
        direct_payment_amount: request[:direct_payment_amount],
        direct_payment_count: request[:direct_payment_count]
      }

      # settlement!
      # TODO: store client totals!
      s = terminal_settle! terminal_totals: terminal_totals

      host_totals = {
        batch_id: s.batch_id,

        authorize_amount: s.authorize_amount,
        authorize_count: s.authorize_count,
        purchase_amount: s.purchase_amount,
        purchase_count: s.purchase_count,
        capture_amount: s.capture_amount,
        capture_count: s.capture_count,
        void_amount: s.void_amount,
        void_count: s.void_count,
        refund_amount: s.refund_amount,
        refund_count: s.refund_count,
        direct_payment_amount: s.direct_payment_amount,
        direct_payment_count: s.direct_payment_count,

        server_time: Time.now
      }

      if s.status != 'approved'
        log_and_go(terminal_totals: terminal_totals, host_totals: host_totals) do
          raise SettlementMismatch.new("totals mismatch for terminal id #{terminal.id}")
        end
      end

      ctx.response = {
        status: s.status,
      }.merge(host_totals)
    end


    private


  end

end
