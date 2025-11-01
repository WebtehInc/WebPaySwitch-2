class Terminal
  class EcommercePosSettlement
    include Functional
    include Backgroundable
    sidekiq_options lock: :until_and_while_executing

    def call
      Terminal.where(location_indicator: 'e-commerce').where{|o| (o.last_settlement_at <= 1.day.ago) | Sequel[last_settlement_at: nil]}.
        use_cursor(:rows_per_fetch=>100).
        each do |terminal|
          InfoSwitch.log.info("EcommercePosSettlement: settling terminal with id #{terminal.id} tid #{terminal.tid} mid #{terminal.mid} batch_id #{terminal.batch_id} name: '#{terminal.name}'")
          terminal.settle!
        end
    end
  end
end
