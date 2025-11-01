class MigrateTransactionLogToJson < ActiveRecord::Migration[5.2]
  def change
    remove_column :transaction_logs, :log
    add_column :transaction_logs, :log, :json
  end
end
