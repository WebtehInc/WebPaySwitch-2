class TerminalAcquirerSettlement < Sequel::Model

  many_to_one :terminal_acquiring_account
  many_to_one :terminal
  many_to_one :acquirer

  def settled_transactions_dataset
    transactions_dataset.
      where(transaction_type: ['purchase', 'capture', 'refund']).
      where(status: 'approved')
  end

  def transactions_dataset
    Transaction.where(terminal_acquiring_account_id: terminal_acquiring_account_id, tacq_batch_id: batch_id)
  end

  def created_at_with_tz
    return created_at if ENV['CREATED_AT_FIX_BREAKOFF'] && created_at && created_at.to_i <= ENV['CREATED_AT_FIX_BREAKOFF'].to_i

    tz = terminal.client_application_version.parameters.with_indifferent_access['tz'] || InfoSwitch.time_zone
    created_at.in_time_zone(tz)
  end
end
