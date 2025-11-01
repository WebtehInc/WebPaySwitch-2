class RenameLogColumnInTransactionLog < ActiveRecord::Migration[5.2]
  def change
    rename_column :transaction_logs, :compressed_log, :log
  end
end
