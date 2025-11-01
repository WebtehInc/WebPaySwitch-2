class TweakTerminalIdIndexOnTransactionsToIncludeSystanCreatedAt < ActiveRecord::Migration
  def change
    remove_index :transactions, :name => :index_transactions_on_terminal_id
    add_index :transactions, [:terminal_id, :systan, :created_at]
  end
end
