class ResponseCode

  class UnknownStatus < StandardError; end

  STATUSES = [
    [ 'approved', '0000', 'transaction approved' ],
    [ 'approved', '0001', 'Underpaid (APPROVED)'],

    [ 'pending',  '0100', 'transaction pending' ],

    [ 'declined', '1050', 'declined'],

    [ 'referral', '1053', 'Call acquirer'],

    [ 'declined', '1054', 'declined by issuer'],
    [ 'declined', '1054', 'DCC: card not eligible'],
    [ 'declined', '1054', 'DCC: unsupported conversion'],
    [ 'declined', '1055', 'Magstripe executed with emv-capable card'],
    [ 'declined', '1056', 'Underpaid (DECLINED)'],

    # Issuer decline codes: 05, 51, 54, 55, 61, 65
    [ 'declined', '1105', 'Do not honor'],
    [ 'declined', '1151', 'Not sufficient funds'],
    [ 'declined', '1154', 'Expired card'],
    [ 'declined', '1155', 'Incorrect PIN'],
    [ 'declined', '1161', 'Exceeds withdrawal amount limit'],
    [ 'declined', '1165', 'Maximum number of times used'],
    [ 'declined', '1170', 'Require single-tap PIN'],

    [ 'approved', '1301', 'Reversal not supported, perform manual cashback'],

    [ 'declined', '5000', 'technical error' ],
    [ 'declined', '5000', 'unknown error' ],

    [ 'declined', '5001', 'validation error' ],
    [ 'declined', '5001', 'EMV validation error' ],
    [ 'declined', '5001', 'PIN validation error' ],
    [ 'declined', '5001', 'DCC validation error' ],

    [ 'declined', '5001', 'DCC transaction not found'],
    [ 'declined', '5001', 'transaction not authorized for DCC'],
    [ 'declined', '5001', 'Amount or currency does not match the approved DCC'],
    [ 'declined', '5001', 'Duplicate transaction'],
    [ 'declined', '5001', 'Card does not match the approved DCC'],
    [ 'declined', '5001', 'Currency must be the same as in the original authorization'],
    [ 'declined', '5001', 'PAN must be the same as in the original authorization'],
    [ 'declined', '5001', 'Original transaction must be an authorization'],
    [ 'declined', '5001', 'Authorization has expired'],
    [ 'declined', '5001', 'Transaction not found'],
    [ 'declined', '5001', 'Insufficient amount left'],
    [ 'declined', '5001', 'No associated acquirer'],
    [ 'declined', '5001', 'No active acquiring accounts'],
    [ 'declined', '5001', 'Unsupported transaction type'],
    [ 'declined', '5001', 'Unknown terminal'],
    [ 'declined', '5001', 'Unsupported currency'],
    [ 'declined', '5001', 'Unsupported installments'],
    [ 'declined', '5001', 'Unsupported expected transaction type'],

    [ 'declined', '5002', 'Invalid session PIN key, execute configure-terminal'],

    [ 'declined', '5003', 'Gateway error'],

    # TESTS
    [ 'declined', '5001', 'No more Pies :-('],
  ]

  def self.statuses_hash
    @statuses_hash ||= Hash[
      STATUSES.map do |s|
        [ s[2], s ]
      end
    ]
  end

  def initialize msg
    @status_hash = self.class.statuses_hash[msg].try(:dup) || raise(UnknownStatus.new("unknown status '#{msg}'"))
  end

  RC_APPROVED         = new('transaction approved').freeze
  RC_PENDING          = new('transaction pending').freeze

  RC_MAXIMUM_NUMBER_OF_TIMES_USED = new('Maximum number of times used').freeze
  RC_INCORRECT_PIN = new('Incorrect PIN').freeze
  RC_GATEWAY_ERROR = new('Gateway error').freeze

  RC_VOICE_REFERRAL = new('Call acquirer').freeze

  RC_DECLINED         = new('declined').freeze
  RC_ISSUER_DECLINED  = new('declined by issuer').freeze

  # Issuer decline codes: 05, 51, 54, 55, 61
  RC_ISSUER_DO_NOT_HONOR = new('Do not honor').freeze
  RC_ISSUER_INSUFFICIENT_FUNDS = new('Not sufficient funds').freeze
  RC_ISSUER_EXPIRED_CARD       = new('Expired card').freeze
  RC_ISSUER_EXCEEDS_AMOUNT_WITHDRAW_LIMIT = new('Exceeds withdrawal amount limit').freeze
  RC_ISSUER_REQUIRE_SINGLE_TAP_PIN = new('Require single-tap PIN').freeze
  # RC_ISSUER_REQUIRE_CHIP = new('Require Chip').freeze # lets just use maximum number of time used for now

  RC_NO_ASSOCIATED_ACQUIRER  = new('No associated acquirer').freeze
  RC_NO_ACTIVE_TACQS         = new('No active acquiring accounts').freeze

  RC_DCC_CARD_NOT_ELIGIBLE = new('DCC: card not eligible').freeze
  RC_DCC_UNSUPPORTED_CONVERSION = new('DCC: unsupported conversion').freeze

  RC_TECHNICAL_ERROR  = new('technical error').freeze
  RC_UNKNOWN_ERROR    = new('unknown error').freeze

  RC_VALIDATION_ERROR = new('validation error').freeze
  RC_EMV_VALIDATION_ERROR = new('EMV validation error').freeze
  RC_PIN_VALIDATION_ERROR = new('PIN validation error').freeze
  RC_DCC_VALIDATION_ERROR = new('DCC validation error').freeze
  RC_MAGSTRIPE_WITH_EMV_CARD = new('Magstripe executed with emv-capable card').freeze

  RC_DCC_TRANSACTION_NOT_FOUND = new('DCC transaction not found').freeze
  RC_TRANSACTION_NOT_AUTHORIZED_FOR_DCC = new('transaction not authorized for DCC').freeze
  RC_INVALID_SESSION_PIN_KEY = new('Invalid session PIN key, execute configure-terminal').freeze
  RC_DCC_AMT_OR_CURRENCY_MISMATCH = new('Amount or currency does not match the approved DCC').freeze
  RC_DUPLICATE_TRANSACTION = new('Duplicate transaction').freeze
  RC_DCC_CARD_MISMATCH = new('Card does not match the approved DCC').freeze
  RC_CURRENCY_MISMATCH = new('Currency must be the same as in the original authorization').freeze
  RC_PAN_MISMATCH = new('PAN must be the same as in the original authorization').freeze
  RC_INSUFFICIENT_AMOUNT_LEFT = new('Insufficient amount left').freeze
  RC_ORIGINAL_TRANSACTION_MUST_BE_AN_AUTH = new('Original transaction must be an authorization').freeze
  RC_AUTHORIZATION_EXPIRED = new('Authorization has expired').freeze
  RC_TRANSACTION_NOT_FOUND = new('Transaction not found').freeze
  RC_UNKNOWN_TERMINAL = new('Unknown terminal').freeze

  RC_UNSUPPORTED_TRANSACTION_TYPE = new('Unsupported transaction type').freeze
  RC_UNSUPPORTED_EXPECTED_TRANSACTION_TYPE = new('Unsupported expected transaction type').freeze
  RC_UNSUPPORTED_CURRENCY = new('Unsupported currency').freeze
  RC_UNSUPPORTED_INSTALLMENTS = new('Unsupported installments').freeze

  RC_PERFORM_MANUAL_CASHBACK = new('Reversal not supported, perform manual cashback').freeze

  RC_UNDERPAID_APPROVED = new('Underpaid (APPROVED)').freeze
  RC_UNDERPAID_DECLINED = new('Underpaid (DECLINED)').freeze

  def self.msg msg
    new(msg)
  end

  def with attrs
    rv = dup
    rv.send("attrs=", attrs)
    rv
  end

  def status
    @status_hash[0]
  end

  def response_code
    @status_hash[1]
  end
  alias_method :rc, :response_code

  def response_message
    interpolate @status_hash[2], attrs
  end
  alias_method :msg, :response_message

  def ==(rc)
    status_hash == rc.send(:status_hash)
  end

  def to_s
    "#{status}: #{response_code} #{response_message}"
  end

  private

  attr_accessor :status_hash

  def attrs= attrs
    @attrs ||= {}
    @attrs.merge!(attrs)
  end

  def attrs
    @attrs || {}
  end

  def interpolate string, hash
    rv = string.clone

    hash.each do |k, v|
      rv.gsub!("%{#{k}}", v)
    end

    rv = rv + ": " + hash[:append] if hash[:append]
    rv = hash[:prepend] + ": " + rv if hash[:prepend]

    rv
  end

end
