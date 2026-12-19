class CreatePaymentsAndPayouts < ActiveRecord::Migration[7.2]
  def change
    create_table :payments, id: :uuid do |t|
      t.references :merchant, type: :uuid, null: false, foreign_key: true, index: false
      t.string :idempotency_key, null: false
      t.string :request_fingerprint, null: false
      t.string :order_id, null: false
      t.bigint :amount, null: false
      t.bigint :fee_amount, null: false, default: 0
      t.string :currency, null: false
      t.string :country
      t.string :status, null: false, default: "processing"
      t.string :error_code
      t.text :customer_email
      t.string :return_url
      t.string :notification_url
      t.jsonb :payment_data, null: false, default: {}
      t.datetime :paid_at
      t.timestamps
      t.index %i[merchant_id idempotency_key], unique: true
      t.index %i[merchant_id created_at]
      t.index %i[status created_at]
      t.check_constraint "amount > 0", name: "payments_amount_positive"
      t.check_constraint "fee_amount BETWEEN 0 AND amount", name: "payments_fee_range"
    end

    create_table :payment_attempts, id: :uuid do |t|
      t.references :payment, type: :uuid, null: false, foreign_key: true
      t.references :provider_account, type: :uuid, null: false, foreign_key: true
      t.string :status, null: false, default: "sent"
      t.string :provider_reference
      t.string :error_code
      t.integer :poll_count, null: false, default: 0
      t.datetime :next_poll_at
      t.timestamps
      t.index %i[status next_poll_at]
    end

    create_table :payouts, id: :uuid do |t|
      t.references :merchant, type: :uuid, null: false, foreign_key: true, index: false
      t.references :provider_account, type: :uuid, null: false, foreign_key: true
      t.string :idempotency_key, null: false
      t.string :request_fingerprint, null: false
      t.string :order_id, null: false
      t.bigint :amount, null: false
      t.bigint :fee_amount, null: false, default: 0
      t.string :currency, null: false
      t.string :country
      t.text :destination, null: false
      t.string :status, null: false, default: "sent"
      t.string :provider_reference
      t.string :error_code
      t.string :notification_url
      t.integer :poll_count, null: false, default: 0
      t.datetime :next_poll_at
      t.datetime :paid_at
      t.timestamps
      t.index %i[merchant_id idempotency_key], unique: true
      t.index %i[merchant_id created_at]
      t.index %i[status next_poll_at]
      t.check_constraint "amount > 0", name: "payouts_amount_positive"
      t.check_constraint "fee_amount >= 0", name: "payouts_fee_non_negative"
    end
  end
end
