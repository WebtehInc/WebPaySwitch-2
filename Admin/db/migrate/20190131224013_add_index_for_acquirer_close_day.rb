class AddIndexForAcquirerCloseDay < ActiveRecord::Migration[4.2]
  def change
    add_index "transactions", ['acquirer_id', 'acq_batch_id'],
      name: "index_transactions_on_acquirer_close_day",
      where: "(((direction)::text = 'response'::text) AND ((status)::text = 'approved'::text))", using: :btree
  end
end
