class CreateTransactions < ActiveRecord::Migration
  def change
    create_table :transactions do |t|
      t.references :merchant, index: true, foreign_key: true
      t.references :terminal, index: true, foreign_key: true
      t.references :terminal_acquiring_account, index: true, foreign_key: true
      t.references :acquirer, foreign_key: true

      t.integer :batch_id
      t.string :direction
      t.string :transaction_type

      t.string :tid
      t.string :mid

      t.string :hashed_pan
      t.string :masked_pan
      t.string :cc_brand
      t.string :cc_issuer

      t.boolean :offline
      t.integer :amount
      t.integer :currency
      t.integer :installments
      t.integer :grace_period
      t.integer :systan
      t.string :expiration_date

      t.string :approval_code
      t.string :response_code
      t.string :response_message
      t.integer :reference_number
      t.string :status

      t.string :acq_tid
      t.string :acq_mid
      t.string :acq_transaction_type
      t.integer :acq_batch_id
      t.integer :acq_systan
      t.integer :acq_reference_number
      t.integer :acq_amount
      t.integer :acq_currency
      t.string  :acq_response_code
      t.string  :acq_response_message
      t.string  :gateway

      t.boolean :dcc_performed
      t.integer :currency_exchange_margin
      t.float   :currency_exchange_rate

      t.datetime :client_created_at
      t.datetime :transmission_time
      t.integer  :time_spent

      t.json :custom_attributes_data

      t.string :db_key_label

      t.timestamps null: false
    end

    add_index :transactions, :reference_number
  end

end
