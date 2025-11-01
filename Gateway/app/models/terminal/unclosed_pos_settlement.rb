class Terminal
  class UnclosedPosSettlement
    include Functional
    include Backgroundable
    sidekiq_options lock: :until_and_while_executing

    def call options = {}
      options = options.with_indifferent_access
      days_ago = options.delete(:days_ago)&.day&.ago || 5.days.ago

      Terminal.where{|o| (o.last_settlement_at <= days_ago) | (Sequel[last_settlement_at: nil])}.
        use_cursor(:rows_per_fetch=>1000).
        each do |terminal|
        if terminal.transactions_dataset.where(batch_id: terminal.batch_id).any?
          InfoSwitch.log.info("UnclosedPosSettlement(#{days_ago} days ago): settling terminal with id #{terminal.id} tid #{terminal.tid} mid #{terminal.mid} batch_id #{terminal.batch_id} name: '#{terminal.name}'")
          terminal.settle!
        end
      end
    end
  end
end
