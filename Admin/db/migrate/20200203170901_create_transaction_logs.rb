class CreateTransactionLogs < ActiveRecord::Migration[5.2]
  def change
    create_table :transaction_logs do |t|
      t.integer :merchant_id
      t.integer :terminal_id
      t.integer :transaction_id
      t.integer :client_application_version_id
      t.integer :batch_id
      t.integer :systan
      t.string :masked_pan

      t.string :transaction_type
      t.integer :amount
      t.integer :currency

      t.boolean :offline
      t.string :status
      t.string :response_message

      t.datetime :pos_time

      t.binary :compressed_log

      t.datetime "created_at", null: false

      t.index ["transaction_id"]
      t.index ["merchant_id"]
      t.index ["terminal_id", "systan"]
      t.index ["client_application_version_id"]
    end
  end
end
