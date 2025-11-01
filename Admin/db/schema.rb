# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# Note that this schema.rb definition is the authoritative source for your
# database schema. If you need to create the application database on another
# system, you should be using db:schema:load, not running all the migrations
# from scratch. The latter is a flawed and unsustainable approach (the more migrations
# you'll amass, the slower it'll run and the greater likelihood for issues).
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema.define(version: 2021_11_23_121122) do

  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_stat_statements"
  enable_extension "pgcrypto"
  enable_extension "plpgsql"

  create_table "acquirer_settlements", id: :serial, force: :cascade do |t|
    t.integer "acquirer_id"
    t.string "status"
    t.string "business_date"
    t.integer "batch_id"
    t.bigint "authorize_amount", default: 0
    t.integer "authorize_count", default: 0
    t.bigint "purchase_amount", default: 0
    t.integer "purchase_count", default: 0
    t.bigint "capture_amount", default: 0
    t.integer "capture_count", default: 0
    t.bigint "void_amount", default: 0
    t.integer "void_count", default: 0
    t.bigint "refund_amount", default: 0
    t.integer "refund_count", default: 0
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "direct_payment_rev_count"
    t.bigint "direct_payment_rev_amount"
    t.integer "direct_payment_count"
    t.bigint "direct_payment_amount"
    t.index ["acquirer_id"], name: "index_acquirer_settlements_on_acquirer_id"
  end

  create_table "acquirers", id: :serial, force: :cascade do |t|
    t.string "logid"
    t.string "issuer_logid_csv"
    t.string "name"
    t.boolean "manages_link_uptime"
    t.string "jsecmodule_url"
    t.string "jsecmodule_node"
    t.string "gateway", limit: 30
    t.string "dcc_provider", limit: 30
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "batch_id", default: 1
    t.string "business_date"
    t.string "pin_key_label"
    t.string "pin_key_value"
    t.string "pin_key_kcv"
    t.string "mac_key_label"
    t.string "mac_key_value"
    t.string "mac_key_kcv"
  end

  create_table "active_admin_comments", id: :serial, force: :cascade do |t|
    t.integer "acquirer_id"
    t.integer "merchant_id"
    t.string "namespace"
    t.text "body"
    t.string "resource_id", null: false
    t.string "resource_type", null: false
    t.integer "author_id"
    t.string "author_type"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["author_type", "author_id"], name: "index_active_admin_comments_on_author_type_and_author_id"
    t.index ["namespace"], name: "index_active_admin_comments_on_namespace"
    t.index ["resource_type", "resource_id"], name: "index_active_admin_comments_on_resource_type_and_resource_id"
  end

  create_table "admin_users", id: :serial, force: :cascade do |t|
    t.integer "acquirer_id"
    t.integer "merchant_id"
    t.string "role"
    t.string "email", default: "", null: false
    t.string "encrypted_password", default: "", null: false
    t.string "reset_password_token"
    t.datetime "reset_password_sent_at"
    t.datetime "remember_created_at"
    t.integer "sign_in_count", default: 0, null: false
    t.datetime "current_sign_in_at"
    t.datetime "last_sign_in_at"
    t.inet "current_sign_in_ip"
    t.inet "last_sign_in_ip"
    t.string "confirmation_token"
    t.datetime "confirmed_at"
    t.datetime "confirmation_sent_at"
    t.string "unconfirmed_email"
    t.integer "failed_attempts", default: 0, null: false
    t.string "unlock_token"
    t.datetime "locked_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "password_changed_at"
    t.string "unique_session_id", limit: 20
    t.datetime "last_activity_at"
    t.datetime "expired_at"
    t.string "timezone"
    t.string "api_token"
    t.index ["api_token"], name: "index_admin_users_on_api_token", unique: true
    t.index ["confirmation_token"], name: "index_admin_users_on_confirmation_token", unique: true
    t.index ["email"], name: "index_admin_users_on_email", unique: true
    t.index ["expired_at"], name: "index_admin_users_on_expired_at"
    t.index ["last_activity_at"], name: "index_admin_users_on_last_activity_at"
    t.index ["password_changed_at"], name: "index_admin_users_on_password_changed_at"
    t.index ["reset_password_token"], name: "index_admin_users_on_reset_password_token", unique: true
    t.index ["unlock_token"], name: "index_admin_users_on_unlock_token", unique: true
  end

  create_table "client_application_versions", force: :cascade do |t|
    t.string "logid"
    t.string "name"
    t.json "callbacks", default: []
    t.json "parameters", default: {}
    t.integer "active_terminals_count", default: -1
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "client_type"
    t.string "status", default: "active"
    t.index ["logid"], name: "index_client_application_versions_on_logid"
  end

  create_table "events", id: :serial, force: :cascade do |t|
    t.integer "merchant_id"
    t.integer "terminal_id"
    t.integer "transaction_id"
    t.string "reference_class"
    t.integer "reference_id"
    t.text "data"
    t.string "error_class"
    t.string "error_message"
    t.string "severity", default: "error"
    t.string "worker"
    t.text "backtrace"
    t.string "backtrace_hash"
    t.text "request"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.integer "counter", default: 1
    t.index ["created_at"], name: "index_events_on_created_at"
  end

  create_table "exchange_rates", id: :serial, force: :cascade do |t|
    t.string "provider"
    t.integer "base_currency"
    t.integer "target_currency"
    t.float "rate"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "file_exchanges", id: :serial, force: :cascade do |t|
    t.integer "merchant_id"
    t.integer "acquirer_id"
    t.string "reference_class"
    t.integer "reference_id"
    t.string "direction"
    t.string "description"
    t.integer "file_size"
    t.integer "record_count"
    t.string "file_name"
    t.string "file_path"
    t.string "status"
    t.json "meta_data", default: {}
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "sql_query"
    t.index ["acquirer_id"], name: "index_file_exchanges_on_acquirer_id"
    t.index ["merchant_id"], name: "index_file_exchanges_on_merchant_id"
  end

  create_table "file_uploads", id: :serial, force: :cascade do |t|
    t.integer "merchant_id"
    t.integer "terminal_id"
    t.integer "transaction_id"
    t.string "original_file_name"
    t.string "file_path"
    t.string "status"
    t.boolean "is_encrypted"
    t.string "encryption_key"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "merchants", id: :serial, force: :cascade do |t|
    t.string "name"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.text "card_settings"
    t.string "authenticity_token"
    t.string "api_secret"
    t.json "callbacks", default: []
    t.json "custom_attributes", default: {}
  end

  create_table "old_passwords", id: :serial, force: :cascade do |t|
    t.string "encrypted_password", null: false
    t.string "password_archivable_type", null: false
    t.integer "password_archivable_id", null: false
    t.datetime "created_at"
    t.index ["password_archivable_type", "password_archivable_id"], name: "index_password_archivable"
  end

  create_table "raw_messages", id: :serial, force: :cascade do |t|
    t.integer "transaction_id"
    t.string "kind"
    t.text "encrypted"
    t.string "db_key_label"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["transaction_id"], name: "index_raw_messages_on_transaction_id"
  end

  create_table "terminal_acquirer_settlements", id: :serial, force: :cascade do |t|
    t.integer "merchant_id"
    t.integer "acquirer_id"
    t.integer "terminal_id"
    t.integer "terminal_acquiring_account_id"
    t.string "status"
    t.integer "batch_id"
    t.integer "authorize_amount", default: 0
    t.integer "authorize_count", default: 0
    t.integer "purchase_amount", default: 0
    t.integer "purchase_count", default: 0
    t.integer "capture_amount", default: 0
    t.integer "capture_count", default: 0
    t.integer "authorize_rev_amount", default: 0
    t.integer "authorize_rev_count", default: 0
    t.integer "purchase_rev_amount", default: 0
    t.integer "purchase_rev_count", default: 0
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "acq_batch_id"
    t.integer "refund_amount", default: 0
    t.integer "refund_count", default: 0
    t.integer "refund_rev_amount", default: 0
    t.integer "refund_rev_count", default: 0
    t.integer "capture_rev_amount", default: 0
    t.integer "capture_rev_count", default: 0
    t.integer "direct_payment_count"
    t.integer "direct_payment_amount"
    t.integer "direct_payment_rev_count"
    t.integer "direct_payment_rev_amount"
    t.index ["terminal_acquiring_account_id"], name: "idx_terminal_acquirer_id"
    t.index ["terminal_id"], name: "index_terminal_acquirer_settlements_on_terminal_id"
  end

  create_table "terminal_acquiring_accounts", id: :serial, force: :cascade do |t|
    t.integer "merchant_id"
    t.integer "terminal_id"
    t.integer "acquirer_id"
    t.string "tid", limit: 255
    t.string "mid", limit: 16
    t.string "mcc", limit: 4
    t.string "name", limit: 23
    t.string "city", limit: 15
    t.string "country", limit: 2
    t.string "postal_code", limit: 10
    t.string "status", limit: 20
    t.integer "batch_id", default: 1
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "address"
    t.string "logid"
    t.index ["acquirer_id"], name: "index_terminal_acquiring_accounts_on_acquirer_id"
    t.index ["terminal_id", "logid"], name: "index_terminal_acquiring_accounts_on_terminal_id_and_logid", unique: true
  end

  create_table "terminal_keys", id: :serial, force: :cascade do |t|
    t.integer "merchant_id"
    t.integer "terminal_id"
    t.string "kind"
    t.string "kcv"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "value"
    t.index ["terminal_id"], name: "index_terminal_keys_on_terminal_id"
  end

  create_table "terminal_settlements", id: :serial, force: :cascade do |t|
    t.integer "merchant_id"
    t.integer "terminal_id"
    t.string "status"
    t.integer "batch_id"
    t.integer "authorize_amount", default: 0
    t.integer "authorize_count", default: 0
    t.integer "purchase_amount", default: 0
    t.integer "purchase_count", default: 0
    t.integer "capture_amount", default: 0
    t.integer "capture_count", default: 0
    t.integer "void_amount", default: 0
    t.integer "void_count", default: 0
    t.integer "refund_amount", default: 0
    t.integer "refund_count", default: 0
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "direct_payment_count"
    t.integer "direct_payment_amount"
    t.index ["merchant_id"], name: "index_terminal_settlements_on_merchant_id"
    t.index ["terminal_id"], name: "index_terminal_settlements_on_terminal_id"
  end

  create_table "terminals", id: :serial, force: :cascade do |t|
    t.integer "merchant_id"
    t.string "name"
    t.string "tid"
    t.string "mid"
    t.string "status"
    t.string "load_balancer"
    t.string "default_acquirer_logid"
    t.boolean "debug", default: false
    t.string "authenticity_token"
    t.string "secret"
    t.boolean "attended", default: true
    t.string "location_indicator", default: "merchant"
    t.string "old_tmk_kcv_not_in_use"
    t.string "application_version"
    t.datetime "last_configure_terminal_at"
    t.integer "parameter_version_terminal"
    t.integer "parameter_version_host", default: 0
    t.json "terminal_parameters", default: {}
    t.integer "batch_id", default: 1
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "old_tmk_not_in_use"
    t.string "installment_options", default: "DummyInstallments"
    t.datetime "last_settlement_at"
    t.string "security_profile"
    t.index ["authenticity_token"], name: "index_terminals_on_authenticity_token"
    t.index ["merchant_id"], name: "index_terminals_on_merchant_id"
  end

  create_table "transaction_archives", force: :cascade do |t|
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
    t.index ["acquirer_id", "acq_batch_id"], name: "index_transaction_archives_on_acquirer_id_and_acq_batch_id", where: "(((direction)::text = 'response'::text) AND ((status)::text = 'approved'::text))"
    t.index ["merchant_id"], name: "index_transaction_archives_on_merchant_id"
    t.index ["reference_number"], name: "index_transaction_archives_on_reference_number"
    t.index ["terminal_acquiring_account_id", "tacq_batch_id"], name: "trx_archive_tacq_id_tacq_batch_id_idx", where: "(((direction)::text = 'response'::text) AND ((status)::text = 'approved'::text))"
    t.index ["terminal_acquiring_account_id"], name: "index_transaction_archives_on_terminal_acquiring_account_id"
    t.index ["terminal_id", "batch_id"], name: "index_transaction_archives_on_terminal_id_and_batch_id", where: "(((direction)::text = 'response'::text) AND ((status)::text = 'approved'::text))"
    t.index ["terminal_id", "systan", "created_at"], name: "trx_archive_terminal_id_systan_created_at_idx"
  end

  create_table "transaction_logs", force: :cascade do |t|
    t.integer "merchant_id"
    t.integer "terminal_id"
    t.integer "transaction_id"
    t.integer "client_application_version_id"
    t.integer "batch_id"
    t.integer "systan"
    t.string "masked_pan"
    t.string "transaction_type"
    t.integer "amount"
    t.integer "currency"
    t.boolean "offline"
    t.string "status"
    t.string "response_message"
    t.datetime "pos_time"
    t.datetime "created_at", null: false
    t.json "log"
    t.index ["client_application_version_id"], name: "index_transaction_logs_on_client_application_version_id"
    t.index ["merchant_id"], name: "index_transaction_logs_on_merchant_id"
    t.index ["terminal_id", "systan"], name: "index_transaction_logs_on_terminal_id_and_systan"
    t.index ["transaction_id"], name: "index_transaction_logs_on_transaction_id"
  end

  create_table "transactions", id: :serial, force: :cascade do |t|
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
    t.index ["acquirer_id", "acq_batch_id"], name: "index_transactions_on_acquirer_close_day", where: "(((direction)::text = 'response'::text) AND ((status)::text = 'approved'::text))"
    t.index ["merchant_id"], name: "index_transactions_on_merchant_id"
    t.index ["reference_number"], name: "index_transactions_on_reference_number"
    t.index ["terminal_acquiring_account_id", "tacq_batch_id"], name: "index_transactions_acquirer_export", where: "(((direction)::text = 'response'::text) AND ((status)::text = 'approved'::text))"
    t.index ["terminal_acquiring_account_id"], name: "index_transactions_on_terminal_acquiring_account_id"
    t.index ["terminal_id", "batch_id"], name: "index_transactions_settlement", where: "(((direction)::text = 'response'::text) AND ((status)::text = 'approved'::text))"
    t.index ["terminal_id", "systan", "created_at"], name: "index_transactions_on_terminal_id_and_systan_and_created_at"
  end

  create_table "versions", id: :serial, force: :cascade do |t|
    t.integer "admin_user_id"
    t.integer "merchant_id"
    t.integer "acquirer_id"
    t.string "item_type", null: false
    t.integer "item_id", null: false
    t.string "event", null: false
    t.string "whodunnit"
    t.json "object"
    t.json "object_changes"
    t.datetime "created_at"
    t.index ["acquirer_id"], name: "index_versions_on_acquirer_id"
    t.index ["admin_user_id"], name: "index_versions_on_admin_user_id"
    t.index ["item_type", "item_id"], name: "index_versions_on_item_type_and_item_id"
    t.index ["merchant_id"], name: "index_versions_on_merchant_id"
  end

  add_foreign_key "acquirer_settlements", "acquirers"
  add_foreign_key "file_exchanges", "acquirers"
  add_foreign_key "file_exchanges", "merchants"
  add_foreign_key "terminal_acquirer_settlements", "terminal_acquiring_accounts"
  add_foreign_key "terminal_acquirer_settlements", "terminals"
  add_foreign_key "terminal_acquiring_accounts", "acquirers"
  add_foreign_key "terminal_acquiring_accounts", "terminals"
  add_foreign_key "terminal_keys", "terminals"
  add_foreign_key "terminal_settlements", "merchants"
  add_foreign_key "terminal_settlements", "terminals"
  add_foreign_key "terminals", "merchants"
  add_foreign_key "versions", "acquirers"
  add_foreign_key "versions", "admin_users"
  add_foreign_key "versions", "merchants"

  Rake::Task["db:backend:install"].invoke

end
