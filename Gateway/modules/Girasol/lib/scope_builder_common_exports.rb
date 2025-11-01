module Girasol
  module ScopeBuilderCommonExports

    # For hosts that:
    #
    #   1. are batch-centric - a trx is inside a batch or it didn't happen
    #   2. trx are non-voidable after closing of the batch
    #   3. every trx has 1 record in the file - meaning a refunded trx will have only the refund record inside
    #   4. corollary of 3. - no incremental voiding
    #

    def self.build_scope_for_batch tacq_batch
      join_scope = Transaction.from(Sequel[:transactions].as(:tf)).
        left_join(Sequel[:transactions].as(:t), Sequel[:tf][:reference_number] => Sequel[:t][:reference_number],
          Sequel[:t][:status] => 'approved',
          Sequel[:t][:transaction_type] => ['purchase', 'refund', 'capture', 'adjustment'],
          Sequel[:t][:tacq_batch_id] => tacq_batch.batch_id
        ) do |t, tf, js|
        Sequel.qualify(tf, :id) < Sequel.qualify(t, :id)
      end.
        where(Sequel[:t][:id] => nil).
        where(Sequel[:tf][:status] => 'approved').
        where(Sequel[:tf][:direction] => 'response').
        where(Sequel[:tf][:transaction_type] => ['purchase', 'refund', 'capture', 'adjustment']).
        where(Sequel[:tf][:tacq_batch_id] => tacq_batch.batch_id).
        select(Sequel.lit('tf.*'))

      scope = Transaction.from(join_scope).where(
        terminal_acquiring_account_id: tacq_batch.terminal_acquiring_account_id,
        tacq_batch_id: tacq_batch.batch_id,
      ).
        order(:id)

      scope
    end

    def self.build_scope_for_admin acquirer, acq_batch_id
      join_scope = Transaction.
        from(Sequel[:transactions].as(:tf)).
        left_join(Sequel[:transactions].as(:t), Sequel[:tf][:reference_number] => Sequel[:t][:reference_number],
          Sequel[:t][:status] => 'approved',
          Sequel[:t][:transaction_type] => ['purchase', 'refund', 'capture', 'adjustment'],
        ) do |t, tf, js|
          ( Sequel.qualify(tf, :id) < Sequel.qualify(t, :id) ) &
            ( Sequel.qualify(tf, :tacq_batch_id) =~ Sequel.qualify(t, :tacq_batch_id) )
        end.
          join(
            TerminalAcquirerSettlement.where(:acquirer_id => acquirer.id, :acq_batch_id => acq_batch_id),
            :terminal_acquiring_account_id => Sequel[:tf][:terminal_acquiring_account_id],
            :batch_id => Sequel[:tf][:tacq_batch_id]
          ).
          where(Sequel[:t][:id] => nil).
          select(Sequel.lit('tf.*'))

      rv = apply_trx_scope(Transaction.from(join_scope))
      rv
    end


    private

    def self.apply_trx_scope scope
      scope.
        where(transaction_type: ['purchase', 'refund', 'capture', 'adjustment']).
        where(status: 'approved').
        order(:id)
    end

  end
end
