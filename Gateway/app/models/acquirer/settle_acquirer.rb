class Acquirer
  class SettleAcquirer
    include Functional
    include Backgroundable

    def call acquirer_resolvable, options = {}
      options = options.with_indifferent_access
      a = Acquirer.resolve(acquirer_resolvable) || raise("can't find acquirer with #{acquirer_resolvable}")
      file_export_worker_str = options.delete(:file_export_worker)

      batch_id_for_close = a.batch_id

      # When something breaks during total calculation we leave the batch in a failed state and
      # not run the exports. This is not dangerous by itself, but can lead to unfortunate
      # events.
      s = nil
      DB.transaction do
        s = AcquirerSettlement.new(
          acquirer_id: a.id,
          batch_id: a.batch_id,
          business_date: a.business_date,
          status: 'approved'
        )
        s.save_changes

        a.update(:batch_id=>Sequel.+(Sequel.function(:coalesce, :batch_id, 0), 1)) # do this at the end
        a.reload # if you don't do this the instance's batch_id remains some kind of Sequel builder and not a number

        scope = Transaction.where(acquirer_id: a.id, acq_batch_id: batch_id_for_close)

        s.set(Transaction.build_settlement_totals(scope))
        s.save_changes
        s
      end

      if file_export_worker_str
        file_export_worker_str.constantize.perform_async(acquirer_logid: a.logid, acq_batch_id: s.batch_id)
      end

      s
    rescue Exception => e
      InfoSwitch.log.error(e)
      s.status = 'error'
      s.save_changes
      s
    end

  end
end
