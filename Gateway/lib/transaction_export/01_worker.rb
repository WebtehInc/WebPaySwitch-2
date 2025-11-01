module TransactionExport
  class Worker
    include Functional
    include Backgroundable

    sidekiq_options queue: `hostname`.strip
    sidekiq_options lock: :until_and_while_executing
  end
end
