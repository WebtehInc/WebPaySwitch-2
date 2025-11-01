module TransactionExport
  class IterateBatches
    extend ClassFunctional

    def self.call batches_scope, enqueue_trxs, process_ctxs
      ctxs = []
      batch_count = 0

      batches_scope.use_cursor(:rows_per_fetch=>1000).each do |batch|
        enqueue_trxs[ctxs, batch]
        process_ctxs[ctxs, batch]
        batch_count += 1

        ctxs = []
      end

      {
        batch_count: batch_count
      }
    end

  end
end
