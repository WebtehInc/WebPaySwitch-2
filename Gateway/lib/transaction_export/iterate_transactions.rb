module TransactionExport
  class IterateTransactions
    extend ClassFunctional

    def self.call scope, enqueue_trxs, process_trxs
      ctxs = []
      trx_count = 0
      batch_count = 0

      scope.use_cursor(:rows_per_fetch=>1000).each do |t|
        trx_count += 1
        enqueue_trxs[ctxs, t]
        next if ctxs.count < 1000
        batch_count += 1

        process_trxs[ctxs]
        ctxs = []
      end
      process_trxs[ctxs]
      batch_count += 1

      {
        trx_count: trx_count,
        batch_count: batch_count
      }
    end

  end
end
