module ClientApi::V10

  class Void < ClientApi::V10::Base
    include Functional

    # ClientApi::V10::Void.call(ClientApi::V10::Void.mock_object(t: auth))

    include ClientApi::V10::TransactionCommandsHelpers

    class Request < TransactionCommandsHelpers::Request
      # Card-related attributes
      include ClientApi::V10::TransactionHelpers::CardAttributes
    end


    delegate :remaining_amount_for_void,
      to: :trx_history, prefix: true, allow_nil: true

    def self.mock_object attrs = {}
      t = attrs.delete(:t)
      t = t.trx if t.is_a?(Context)
      card_logid = attrs.delete(:card_logid)

      mock = {
        authenticity_token: t.terminal.authenticity_token,
        application_version: '1.0 Blue Penguin',
        transaction_type: 'void',
        original_rrn: t.try(:reference_number) || 678686868687686,
        amount: t.try(:amount)     || 10001,     # full refund of the default mock authorize is default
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
      validation_error!(ResponseCode::RC_UNSUPPORTED_TRANSACTION_TYPE, append: "#{transaction_type}") unless transaction_type == 'void'
      validation_error!(ResponseCode::RC_TRANSACTION_NOT_FOUND) unless original_auth
      validation_error!(ResponseCode::RC_ORIGINAL_TRANSACTION_MUST_BE_AN_AUTH) unless original_auth_transaction_type == 'authorize'
      validation_error!(ResponseCode::RC_AUTHORIZATION_EXPIRED) unless original_auth_created_at.to_i > (Time.now - 60*60*24*29).to_i
      validation_error!(ResponseCode::RC_CURRENCY_MISMATCH) if original_auth_currency != request[:currency]
      validation_error!(ResponseCode::RC_INSUFFICIENT_AMOUNT_LEFT, append: transaction_type) unless trx_history_remaining_amount_for_void.to_i >= request[:amount].to_i
    end

  end

end
