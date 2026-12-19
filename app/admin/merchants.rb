ActiveAdmin.register Merchant do
  actions :all, except: :destroy
  permit_params :name, :active, :webhook_url, :payment_fee_bps, :payout_fee_bps,
                balances_attributes: %i[id currency max_payment_amount max_payout_amount]

  filter :name
  filter :active

  index do
    id_column
    column :name
    column :active
    column :payment_fee_bps
    column :payout_fee_bps
    actions
  end

  show do
    attributes_table do
      row :id
      row :name
      row :active
      row :webhook_url
      row :payment_fee_bps
      row :payout_fee_bps
      row :created_at
    end
    panel "Балансы и лимиты (минорные единицы)" do
      table_for merchant.balances.order(:currency) do
        column :currency
        column :amount
        column :max_payment_amount
        column :max_payout_amount
      end
    end
  end

  form do |f|
    f.semantic_errors
    f.inputs do
      f.input :name
      f.input :active
      f.input :webhook_url
      f.input :payment_fee_bps, hint: "100 = 1%"
      f.input :payout_fee_bps, hint: "100 = 1%"
    end
    f.inputs "Валюты и лимиты (минорные единицы)" do
      f.has_many :balances, heading: false, allow_destroy: false do |b|
        if b.object.persisted?
          b.input :currency, input_html: { disabled: true }
        else
          b.input :currency, as: :select, collection: Currency::CODES, include_blank: false
        end
        b.input :max_payment_amount
        b.input :max_payout_amount
      end
    end
    f.actions
  end

  action_item :rotate_key, only: :show do
    link_to "Выпустить новый API-ключ", rotate_key_admin_merchant_path(merchant),
            method: :put, data: { confirm: "Старый ключ сразу перестанет работать. Продолжить?" }
  end

  # Ключ показываем один раз прямо в ответе: во flash он попал бы в cookie.
  member_action :rotate_key, method: :put do
    @api_key = resource.rotate_api_key
    resource.save!
    response.headers["Cache-Control"] = "no-store"
    render plain: "Новый API-ключ мерчанта #{resource.name} (показывается один раз):\n\n#{@api_key}\n\n" \
                  "Секрет подписи вебхуков:\n\n#{resource.webhook_secret}\n"
  end
end
