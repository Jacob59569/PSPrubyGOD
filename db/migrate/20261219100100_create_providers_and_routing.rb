class CreateProvidersAndRouting < ActiveRecord::Migration[7.2]
  def change
    create_table :provider_accounts, id: :uuid do |t|
      t.string :name, null: false
      t.string :gateway, null: false
      t.string :currency, null: false
      t.string :base_url, null: false
      t.text :api_key, null: false
      t.text :api_secret, null: false
      t.boolean :active, null: false, default: true
      t.bigint :min_amount
      t.bigint :max_amount
      t.timestamps
    end

    create_table :routing_rules, id: :uuid do |t|
      t.references :provider_account, type: :uuid, null: false, foreign_key: true
      t.string :direction, null: false
      t.string :country, comment: "NULL означает любую страну"
      t.integer :priority, null: false, default: 100, comment: "меньше значение, раньше попытка"
      t.boolean :active, null: false, default: true
      t.timestamps
      t.index %i[direction country priority]
    end
  end
end
