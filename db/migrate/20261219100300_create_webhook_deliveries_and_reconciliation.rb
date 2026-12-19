class CreateWebhookDeliveriesAndReconciliation < ActiveRecord::Migration[7.2]
  def change
    create_table :webhook_deliveries, id: :uuid do |t|
      t.references :merchant, type: :uuid, null: false, foreign_key: true
      t.references :subject, type: :uuid, polymorphic: true, null: false
      t.string :event_type, null: false
      t.string :url, null: false
      t.jsonb :payload, null: false
      t.string :status, null: false, default: "pending"
      t.integer :attempts_count, null: false, default: 0
      t.integer :response_code
      t.string :last_error
      t.datetime :next_attempt_at
      t.datetime :delivered_at
      t.timestamps
      t.index %i[status next_attempt_at]
    end

    create_table :reconciliation_reports, id: :uuid do |t|
      t.references :provider_account, type: :uuid, foreign_key: true, comment: "NULL для внутренней сверки балансов с журналом"
      t.date :date, null: false
      t.integer :checked_count, null: false, default: 0
      t.jsonb :discrepancies, null: false, default: []
      t.timestamps
    end
  end
end
