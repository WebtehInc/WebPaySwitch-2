class Transaction
  class MoveRrnGroupToNewAcquirerBatch
    extend ClassFunctional

    def self.call rrn, options = {}
      rrn_group = Transaction.where(reference_number: rrn)
      a_trx = rrn_group.exclude(:terminal_acquiring_account_id => nil).try(:last) ||
        raise(ArgumentError.new('Valid transaction with this RRN not found, verify RRN is correct'))

      tacq_batch_id = a_trx.terminal_acquiring_account.batch_id
      acq_batch_id = a_trx.acquirer.batch_id
      batch_id = a_trx.terminal.batch_id

      updated_records = rrn_group.update(batch_id: batch_id, tacq_batch_id: tacq_batch_id, acq_batch_id: acq_batch_id)
      rrn_group.push_to_archive
      settlement_rv = a_trx.terminal.settle!

      {
        updated_records: updated_records,
        settlement: settlement_rv,
        batch_id: batch_id,
        tacq_batch_id: tacq_batch_id,
        acq_batch_id: acq_batch_id
      }
    end
  end
end
