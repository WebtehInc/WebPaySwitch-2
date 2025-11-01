class Terminal
  class SettleTerminal
    include Functional
    include Backgroundable
    sidekiq_options lock: :until_and_while_executing

    def call terminal_resolvable, options = {}
      options = options.with_indifferent_access
      s = nil
      t = Terminal.resolve(terminal_resolvable) || raise("couldn't find terminal!")
      terminal_totals = options.delete(:terminal_totals)

      DB.transaction do
        s = TerminalSettlement.new(
          terminal_id: t.id,
          merchant_id: t.merchant_id,
          batch_id: t.batch_id,
          status: 'approved'
        )
        request_custom_attributes = Sequel.pg_json(:custom_attributes_data)['request_custom_attributes']
        scope = Transaction.where(terminal_id: t.id, batch_id: t.batch_id)
                           .where(request_custom_attributes.get_text('skip_pos_settlement_totals') => nil)

        s.set(Transaction.build_settlement_totals(scope))

        # TODO: store client totals somewhere!
        if terminal_totals && diff = Terminal::TotalsDifferences[terminal_totals, s.values]
          InfoSwitch.log.warn "Terminal totals mismatch on #{t.id} for batch ID #{t.batch_id}: #{diff}"
          s.status = 'mismatch'
        end

        s.save_changes

        t.terminal_acquiring_accounts.
          map{ |tacq| tacq.settle!(options.merge(terminal_batch_id: t.batch_id)) }.
          compact

        if t.ecommerce?
          REDIS.with{ |redis| redis.set(CacheKey["Terminal/#{t.id}/transaction_count"], 0) }
        end

        # https://github.com/info-sig/InfoSwitch/issues/228
        t.update(
          :last_settlement_at => Time.now,
          :batch_id=>Sequel.+(Sequel.function(:coalesce, :batch_id, 0), 1)
        ) # do this at the end

        t.refresh
      end

      s
    rescue Exception => e
      Event.exception e, terminal_id: t.try(:id)
      raise "jao" unless s
      s.status = 'error'
      s.save_changes
      s
    end

    def self.handle_trx_counters t
      if t.ecommerce?
        count = REDIS.with do |redis|
          rv = redis.incr CacheKey["Terminal/#{t.id}/transaction_count"]
          redis.expire CacheKey["Terminal/#{t.id}/transaction_count"], 1.day
          rv
        end

        if count % 100 == 0
          perform_async(t.id)
        end
      end
    end

  end
end
