# Все суммы хранятся в минорных единицах валюты (bigint): центаво для BRL, 1e-6 для USDT.
class CreateMerchantsAndBalances < ActiveRecord::Migration[7.2]
  def change
    create_table :merchants, id: :uuid do |t|
      t.string :name, null: false
      t.boolean :active, null: false, default: true
      t.string :api_key_digest, null: false, index: { unique: true }
      t.text :webhook_secret, null: false
      t.string :webhook_url
      t.integer :payment_fee_bps, null: false, default: 0
      t.integer :payout_fee_bps, null: false, default: 0
      t.timestamps
      t.check_constraint "payment_fee_bps BETWEEN 0 AND 10000", name: "merchants_payment_fee_range"
      t.check_constraint "payout_fee_bps BETWEEN 0 AND 10000", name: "merchants_payout_fee_range"
    end

    create_table :balances, id: :uuid do |t|
      t.references :merchant, type: :uuid, null: false, foreign_key: true, index: false
      t.string :currency, null: false
      t.bigint :amount, null: false, default: 0
      t.bigint :max_payment_amount
      t.bigint :max_payout_amount
      t.timestamps
      t.index %i[merchant_id currency], unique: true
      t.check_constraint "amount >= 0", name: "balances_amount_non_negative"
    end

    create_table :ledger_entries do |t|
      t.references :balance, type: :uuid, null: false, foreign_key: true
      t.references :reference, type: :uuid, polymorphic: true, null: false, index: false
      t.string :entry_type, null: false
      t.bigint :amount, null: false
      t.bigint :balance_after, null: false
      t.datetime :created_at, null: false
      # Одна и та же операция не может быть проведена дважды.
      t.index %i[reference_type reference_id entry_type], unique: true, name: "index_ledger_entries_uniqueness"
      t.check_constraint "amount <> 0", name: "ledger_entries_amount_non_zero"
    end
  end
end
