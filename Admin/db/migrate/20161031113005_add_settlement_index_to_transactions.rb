class AddSettlementIndexToTransactions < ActiveRecord::Migration
  def change
    add_index :transactions, [:terminal_id, :batch_id], where: "direction::text = 'response'::text AND status::text = 'approved'::text",
      name: 'index_transactions_settlement'
  end
end
