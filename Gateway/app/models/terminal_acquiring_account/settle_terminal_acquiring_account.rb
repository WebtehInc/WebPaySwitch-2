class TerminalAcquiringAccount
  class SettleTerminalAcquiringAccount
    extend ClassFunctional

    def self.call tacq_resolvable, options = {}
      options = options.with_indifferent_access
      tacq = TerminalAcquiringAccount.resolve(tacq_resolvable) || raise("can't find tacq with id")
      s = nil

      DB.transaction do
        s = TerminalAcquirerSettlement.new(
          acquirer_id:  tacq.acquirer_id,
          acq_batch_id: tacq.acquirer_batch_id,
          terminal_id: tacq.terminal_id,
          merchant_id: tacq.merchant_id,
          terminal_acquiring_account_id: tacq.id,
          batch_id: tacq.batch_id,
          status: 'approved'
        )
        scope = Transaction.where(terminal_id: tacq.terminal_id, terminal_acquiring_account_id: tacq.id, tacq_batch_id: tacq.batch_id)
        scope = scope.where(batch_id: options[:terminal_batch_id]) if options[:terminal_batch_id] # query optimization

        s.set(
          Transaction.build_settlement_totals(
            scope,
            transaction_type_column: :acq_transaction_type,
            transaction_types: Transaction::SETTLEMENT_ACQ_TRANSACTION_TYPES
          )
        )

        # if the tacq is inactive & counts are 0, don't do anything with it
        if tacq.status == 'active' || s.values.detect{|k, v| k =~ /_count/ && v != 0}
          s.save_changes

          # https://github.com/info-sig/InfoSwitch/issues/228
          tacq.update(:batch_id=>Sequel.+(Sequel.function(:coalesce, :batch_id, 0), 1)) # do this at the end

          # do batch upload if necessary for the gateway:
          Gateway::BatchUploadRunner.close_batch(s)

          s
        else
          # https://github.com/info-sig/InfoSwitch/issues/228
          # TODO: remove me, it's a fix to make batch_id 0 if it is NULL
          tacq.update(:batch_id=>Sequel.function(:coalesce, :batch_id, 0))

          nil
        end
      end
    rescue Exception => e
      Event.exception e, terminal_id: tacq.try(:terminal_id)
      s.status = 'error'
      s.save_changes
      s
    end

  end
end
