# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[7.2].define(version: 2026_12_19_100300) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "plpgsql"

  create_table "balances", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "merchant_id", null: false
    t.string "currency", null: false
    t.bigint "amount", default: 0, null: false
    t.bigint "max_payment_amount"
    t.bigint "max_payout_amount"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["merchant_id", "currency"], name: "index_balances_on_merchant_id_and_currency", unique: true
    t.check_constraint "amount >= 0", name: "balances_amount_non_negative"
  end

  create_table "ledger_entries", force: :cascade do |t|
    t.uuid "balance_id", null: false
    t.string "reference_type", null: false
    t.uuid "reference_id", null: false
    t.string "entry_type", null: false
    t.bigint "amount", null: false
    t.bigint "balance_after", null: false
    t.datetime "created_at", null: false
    t.index ["balance_id"], name: "index_ledger_entries_on_balance_id"
    t.index ["reference_type", "reference_id", "entry_type"], name: "index_ledger_entries_uniqueness", unique: true
    t.check_constraint "amount <> 0", name: "ledger_entries_amount_non_zero"
  end

  create_table "merchants", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "name", null: false
    t.boolean "active", default: true, null: false
    t.string "api_key_digest", null: false
    t.text "webhook_secret", null: false
    t.string "webhook_url"
    t.integer "payment_fee_bps", default: 0, null: false
    t.integer "payout_fee_bps", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["api_key_digest"], name: "index_merchants_on_api_key_digest", unique: true
    t.check_constraint "payment_fee_bps >= 0 AND payment_fee_bps <= 10000", name: "merchants_payment_fee_range"
    t.check_constraint "payout_fee_bps >= 0 AND payout_fee_bps <= 10000", name: "merchants_payout_fee_range"
  end

  create_table "payment_attempts", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "payment_id", null: false
    t.uuid "provider_account_id", null: false
    t.string "status", default: "sent", null: false
    t.string "provider_reference"
    t.string "error_code"
    t.integer "poll_count", default: 0, null: false
    t.datetime "next_poll_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["payment_id"], name: "index_payment_attempts_on_payment_id"
    t.index ["provider_account_id"], name: "index_payment_attempts_on_provider_account_id"
    t.index ["status", "next_poll_at"], name: "index_payment_attempts_on_status_and_next_poll_at"
  end

  create_table "payments", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "merchant_id", null: false
    t.string "idempotency_key", null: false
    t.string "request_fingerprint", null: false
    t.string "order_id", null: false
    t.bigint "amount", null: false
    t.bigint "fee_amount", default: 0, null: false
    t.string "currency", null: false
    t.string "country"
    t.string "status", default: "processing", null: false
    t.string "error_code"
    t.text "customer_email"
    t.string "return_url"
    t.string "notification_url"
    t.jsonb "payment_data", default: {}, null: false
    t.datetime "paid_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["merchant_id", "created_at"], name: "index_payments_on_merchant_id_and_created_at"
    t.index ["merchant_id", "idempotency_key"], name: "index_payments_on_merchant_id_and_idempotency_key", unique: true
    t.index ["status", "created_at"], name: "index_payments_on_status_and_created_at"
    t.check_constraint "amount > 0", name: "payments_amount_positive"
    t.check_constraint "fee_amount >= 0 AND fee_amount <= amount", name: "payments_fee_range"
  end

  create_table "payouts", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "merchant_id", null: false
    t.uuid "provider_account_id", null: false
    t.string "idempotency_key", null: false
    t.string "request_fingerprint", null: false
    t.string "order_id", null: false
    t.bigint "amount", null: false
    t.bigint "fee_amount", default: 0, null: false
    t.string "currency", null: false
    t.string "country"
    t.text "destination", null: false
    t.string "status", default: "sent", null: false
    t.string "provider_reference"
    t.string "error_code"
    t.string "notification_url"
    t.integer "poll_count", default: 0, null: false
    t.datetime "next_poll_at"
    t.datetime "paid_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["merchant_id", "created_at"], name: "index_payouts_on_merchant_id_and_created_at"
    t.index ["merchant_id", "idempotency_key"], name: "index_payouts_on_merchant_id_and_idempotency_key", unique: true
    t.index ["provider_account_id"], name: "index_payouts_on_provider_account_id"
    t.index ["status", "next_poll_at"], name: "index_payouts_on_status_and_next_poll_at"
    t.check_constraint "amount > 0", name: "payouts_amount_positive"
    t.check_constraint "fee_amount >= 0", name: "payouts_fee_non_negative"
  end

  create_table "provider_accounts", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "name", null: false
    t.string "gateway", null: false
    t.string "currency", null: false
    t.string "base_url", null: false
    t.text "api_key", null: false
    t.text "api_secret", null: false
    t.boolean "active", default: true, null: false
    t.bigint "min_amount"
    t.bigint "max_amount"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "reconciliation_reports", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "provider_account_id", comment: "NULL для внутренней сверки балансов с журналом"
    t.date "date", null: false
    t.integer "checked_count", default: 0, null: false
    t.jsonb "discrepancies", default: [], null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["provider_account_id"], name: "index_reconciliation_reports_on_provider_account_id"
  end

  create_table "routing_rules", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "provider_account_id", null: false
    t.string "direction", null: false
    t.string "country", comment: "NULL означает любую страну"
    t.integer "priority", default: 100, null: false, comment: "меньше значение, раньше попытка"
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["direction", "country", "priority"], name: "index_routing_rules_on_direction_and_country_and_priority"
    t.index ["provider_account_id"], name: "index_routing_rules_on_provider_account_id"
  end

  create_table "webhook_deliveries", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "merchant_id", null: false
    t.string "subject_type", null: false
    t.uuid "subject_id", null: false
    t.string "event_type", null: false
    t.string "url", null: false
    t.jsonb "payload", null: false
    t.string "status", default: "pending", null: false
    t.integer "attempts_count", default: 0, null: false
    t.integer "response_code"
    t.string "last_error"
    t.datetime "next_attempt_at"
    t.datetime "delivered_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["merchant_id"], name: "index_webhook_deliveries_on_merchant_id"
    t.index ["status", "next_attempt_at"], name: "index_webhook_deliveries_on_status_and_next_attempt_at"
    t.index ["subject_type", "subject_id"], name: "index_webhook_deliveries_on_subject"
  end

  add_foreign_key "balances", "merchants"
  add_foreign_key "ledger_entries", "balances"
  add_foreign_key "payment_attempts", "payments"
  add_foreign_key "payment_attempts", "provider_accounts"
  add_foreign_key "payments", "merchants"
  add_foreign_key "payouts", "merchants"
  add_foreign_key "payouts", "provider_accounts"
  add_foreign_key "reconciliation_reports", "provider_accounts"
  add_foreign_key "routing_rules", "provider_accounts"
  add_foreign_key "webhook_deliveries", "merchants"
end
