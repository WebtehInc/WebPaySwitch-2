class TransactionsArchive < ActiveRecord::Migration[5.2]
  def change
    create_table "transaction_archives", id: :bigint, force: :cascade do |t|
      t.integer "merchant_id"
      t.integer "terminal_id"
      t.integer "terminal_acquiring_account_id"
      t.integer "acquirer_id"
      t.integer "batch_id"
      t.string "direction"
      t.string "transaction_type"
      t.string "tid"
      t.string "mid"
      t.string "hashed_pan"
      t.string "masked_pan"
      t.string "cc_brand"
      t.string "cc_issuer"
      t.boolean "offline"
      t.integer "amount"
      t.integer "currency"
      t.integer "installments"
      t.integer "grace_period"
      t.integer "systan"
      t.string "expiration_date"
      t.string "approval_code"
      t.string "response_code"
      t.string "response_message"
      t.bigint "reference_number"
      t.string "status"
      t.string "acq_tid"
      t.string "acq_mid"
      t.string "acq_transaction_type"
      t.integer "tacq_batch_id"
      t.integer "acq_systan"
      t.bigint "acq_reference_number"
      t.integer "acq_amount"
      t.integer "acq_currency"
      t.string "acq_response_code"
      t.string "acq_response_message"
      t.string "gateway"
      t.boolean "dcc_performed"
      t.integer "currency_exchange_margin"
      t.float "currency_exchange_rate"
      t.datetime "client_created_at"
      t.datetime "transmission_time"
      t.integer "time_spent"
      t.json "custom_attributes_data"
      t.string "db_key_label"
      t.datetime "created_at", null: false
      t.datetime "updated_at", null: false
      t.integer "acq_batch_id"
      t.string "business_date"
      t.integer "client_application_version_id"
      t.string "cardholder_authentication"
      t.string "card_data_entry"
      t.integer "version"
      t.index ["acquirer_id", "acq_batch_id"], where: "(((direction)::text = 'response'::text) AND ((status)::text = 'approved'::text))"
      t.index ["merchant_id"]
      t.index ["reference_number"]
      t.index ["terminal_acquiring_account_id", "tacq_batch_id"], where: "(((direction)::text = 'response'::text) AND ((status)::text = 'approved'::text))", name: :trx_archive_tacq_id_tacq_batch_id_idx
      t.index ["terminal_acquiring_account_id"]
      t.index ["terminal_id", "batch_id"], where: "(((direction)::text = 'response'::text) AND ((status)::text = 'approved'::text))"
      t.index ["terminal_id", "systan", "created_at"], name: :trx_archive_terminal_id_systan_created_at_idx
    end
  end
end
