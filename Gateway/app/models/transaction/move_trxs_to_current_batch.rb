class Transaction
  class MoveTrxsToCurrentBatch
    extend ClassFunctional

    def self.call tacq_resolvable, arg_scope
      tacq = TerminalAcquiringAccount.resolve tacq_resolvable
      raise "can't resolve TACQ from #{tacq_resolvable}" unless tacq
      trx_ids = arg_scope.where(terminal_acquiring_account_id: tacq.id).pluck(:id)
      scope = Transaction.where(terminal_acquiring_account_id: tacq.id, id: trx_ids)

      tacq_batch_id = tacq.batch_id
      acq_batch_id = tacq.acquirer.batch_id
      batch_id = tacq.terminal.batch_id

      updated_records = scope.update(batch_id: batch_id, tacq_batch_id: tacq_batch_id, acq_batch_id: acq_batch_id, updated_at: Time.now)
      scope.push_to_archive

      {
        updated_records: updated_records,
        batch_id: batch_id,
        tacq_batch_id: tacq_batch_id,
        acq_batch_id: acq_batch_id
      }
    end
  end
end
