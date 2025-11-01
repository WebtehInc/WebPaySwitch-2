class OrderHistory < Struct.new(:t)

  delegate :reference_number, to: :t

  delegate :id, to: :acquirer, prefix: true

  delegate :amount, :transaction_type,
    to: :approved_authorization_or_purchase_response, prefix: :original_authorization, allow_nil: true

  delegate :amount,
    to: :last_adjustment, prefix: true, allow_nil: true

  def approved_authorization_or_purchase_response
    @approved_authorization_or_purchase_response ||=
      approved_responses(transaction_type: ['authorize', 'purchase', 'direct_payment']).last
  end

  def last_auto_reversal_response
    @last_auto_reversal_response ||= responses(transaction_type: 'auto_reversal').last
  end

  def last_adjustment
    # TODO: Why we can't rename this to @last_adjustment ?
    @last_adjustment_amount ||= approved_responses(transaction_type: ['authorize', 'purchase', 'adjustment', 'direct_payment']).last
  end

  def remaining_amount_for_capture
    return 0 unless approved_authorization_or_purchase_response
    return 0 if original_authorization_transaction_type == 'purchase'

    @remaining_amount_for_capture ||= last_adjustment_amount -
        approved_responses(transaction_type: 'capture').sum(&:amount) -
        approved_responses(transaction_type: 'void').sum(&:amount)
  end

  def remaining_amount_for_void
    @remaining_amount_for_void ||= remaining_amount_for_capture
  end

  def remaining_amount_for_refund
    @remaining_amount_for_refund ||=
      if original_authorization_transaction_type == 'purchase' || original_authorization_transaction_type == 'direct_payment'
        last_adjustment_amount -
          approved_responses(transaction_type: 'refund').sum(&:amount)
      else
        approved_responses(transaction_type: 'capture').sum(&:amount) -
          approved_responses(transaction_type: 'refund').sum(&:amount)
      end
  end

  # See Adjustment class!
  #
  # when original_auth is an authorization, we adjust the amount available for capture/void
  # when original_auth is a purchase, we adjust the amount available for refund
  def minimum_amount_for_adjustment
    @minimum_amount_for_adjustment ||= begin
      orig_trx = approved_authorization_or_purchase_response or return(0)
      original_amount = orig_trx.amount

      if original_authorization_transaction_type == 'purchase'
        promised_amount = approved_responses(transaction_type: 'refund').sum(&:amount)
      else
        promised_amount = approved_responses(transaction_type: 'capture').sum(&:amount) +
          approved_responses(transaction_type: 'void').sum(&:amount)
      end

      [original_amount, promised_amount].max
    end
  end

  def approved_responses options = {}
    @approved_responses ||= responses.select{ |t| t.status == 'approved' }
    filter_by_options(@approved_responses, options)
  end

  def transactions
    @transactions ||= Transaction.where(reference_number: reference_number).order(:id).all
  end

  # Remove this method when https://github.com/info-sig/InfoSwitch/issues/275 is resolved
  def requests
    @requests ||= transactions.select{ |t| t.direction == 'request' }
  end

  # Remove this method when https://github.com/info-sig/InfoSwitch/issues/275 is resolved
  def responses options = {}
    @responses ||= transactions.select{ |t| t.direction == 'response' }
    filter_by_options(@responses, options)
  end

  # Remove this method when https://github.com/info-sig/InfoSwitch/issues/275 is resolved
  def request
    @request ||= transactions.select{ |t2| t.systan == t2.systan && t2.id <= t.id }.first || t
  end

  # Remove this method when https://github.com/info-sig/InfoSwitch/issues/275 is resolved
  def response
    @response ||= if t.direction == 'response'
                    t
                  else
                    responses.select{ |t2| t.systan == t2.systan }.first
                  end
  end


  private

  def filter_by_options set, options = {}
    trx_types = options.delete(:transaction_type)

    rv = set

    if trx_types
      trx_types = [trx_types] unless trx_types.is_a?(Array)
      rv = rv.select{ |t| trx_types.include?(t.transaction_type) }
    end

    rv
  end


end
