module DatabaseUtils
  class SyncReversedTransactions
    include Functional
    def call
      last_id = last_synced_transaction_id
      Transaction.where{ id >= last_id}.where(status: 'reversed').queue_for_archiving
    end

    def last_synced_transaction_id
      TransactionArchive.where(status: 'reversed').max(:id)
    end
  end
end
