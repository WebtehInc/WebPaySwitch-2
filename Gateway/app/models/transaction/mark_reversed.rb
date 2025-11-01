class Transaction
  class MarkReversed
    include Functional
    include Backgroundable
    sidekiq_options lock: :until_and_while_executing

    def call terminal_id, original_systan, options = {}
      all_trxs = Transaction.where(terminal_id: terminal_id, systan: original_systan).
        where( Sequel.lit("(status != 'reversed' OR status is null)") ).
        where( Sequel.~(transaction_type: ['auto_reversal', 'technical_reversal']) ). # see #721
        where{ created_at > Time.now - SYSTAN_TIMEOUT }
      trxs_to_reverse = all_trxs.where( direction: 'response' )
      count = 0
      trxs_to_reverse.each do |t|
        # when we work with a model object, version is updated automatically
        t.update(status: 'reversed')

        t.redis_archive_push
        count += 1
      end

      timeout = options.delete(:timeout) || TRANSACTION_TIMEOUT

      dangling_trxs = all_trxs.where(Sequel.~(direction: 'response'))
      if dangling_trxs.any?
        # call this function again after timeout, they are stored in redis, see Backgroundable
        Transaction::MarkReversed.perform_in(timeout, terminal_id, original_systan, timeout: timeout)
      end

      {
        update_count: count
      }
    end
  end
end
