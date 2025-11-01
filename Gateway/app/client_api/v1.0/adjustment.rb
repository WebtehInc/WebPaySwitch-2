module ClientApi::V10

  class Adjustment < ClientApi::V10::Base

    # ClientApi::V10::Adjustment.new(ClientApi::V10::Adjustment.mock_object(auth)).call

    include ClientApi::V10::TransactionCommandsHelpers

    class Request < TransactionCommandsHelpers::Request
      # Card-related attributes
      include ClientApi::V10::TransactionHelpers::CardAttributes
    end


    delegate :minimum_amount_for_adjustment,
      to: :trx_history, prefix: true, allow_nil: true

    def self.mock_object attrs = {}
      t = attrs.delete(:t)
      t = t.trx if t.is_a?(Context)
      card_logid = attrs.delete(:card_logid)

      mock = {
        authenticity_token: t.terminal.authenticity_token,
        application_version: '1.0 Blue Penguin',
        transaction_type: 'adjustment',
        original_rrn: t.try(:reference_number) || 678686868687686,
        amount: (t.try(:amount) || 10001)+20,     # adjustment +20 is the default for mocks
        currency: t.try(:currency) || '840',
        created_at: Time.now,
        systan: rand(10**6),
        random: SecureRandom.base64
      }

      if card_logid
        mock.merge!(IssuedCard.find_by_logid(card_logid).attributes_for_transaction(mock, attrs))
      end

      mock.merge!(attrs)

      mock
    end


    private

    def calculate_template_transaction
      @should_have_template_transaction = true
      trx_history_approved_authorization_or_purchase_response
    end

    def validate!
      validation_error!(ResponseCode::RC_UNSUPPORTED_TRANSACTION_TYPE, append: "#{transaction_type}") unless transaction_type == 'adjustment'
      validation_error!(ResponseCode::RC_TRANSACTION_NOT_FOUND) unless original_auth
      validation_error!(ResponseCode::RC_CURRENCY_MISMATCH) if original_auth_currency != request[:currency]

      # TODO: expand the adjustment validators:
      #
      #   * Q: should we allow adjustments of transactions that are out of this batch?
      #   * A: NO, let's see if this crops up during tests as something we need
      #
      #   * Q: how should we present adjustments of transactions out of this batch?
      #   * A: no clue, heavily depending on acquirer setup & capabilities
      #
      #   * Q: should we allow +reduction+ of the original amount, and not just +augmentation+ ?
      #   * A: NO, let's see if this crops up during tests as something we need
      #
      validation_error!(ResponseCode::RC_AUTHORIZATION_EXPIRED) unless original_auth_created_at.to_i > (Time.now - 60*60*24*30*6).to_i
      validation_error!(ResponseCode::RC_INSUFFICIENT_AMOUNT_LEFT, append: transaction_type) unless request[:amount].to_i >= trx_history_minimum_amount_for_adjustment.to_i
    end

  end

end
