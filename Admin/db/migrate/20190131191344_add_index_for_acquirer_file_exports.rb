class AddIndexForAcquirerFileExports < ActiveRecord::Migration[4.2]
  def change
    add_index "transactions", ["terminal_acquiring_account_id", "tacq_batch_id"],
      name: "index_transactions_acquirer_export",
      where: "(((direction)::text = 'response'::text) AND ((status)::text = 'approved'::text))", using: :btree
  end
end
