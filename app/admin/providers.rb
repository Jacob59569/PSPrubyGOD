ActiveAdmin.register ProviderAccount do
  actions :all, except: :destroy
  permit_params :name, :gateway, :currency, :base_url, :api_key, :api_secret, :active, :min_amount, :max_amount

  filter :name
  filter :gateway
  filter :active

  index do
    id_column
    column :name
    column :gateway
    column :currency
    column :active
    actions
  end

  show do
    attributes_table do
      row :name
      row :gateway
      row :currency
      row :base_url
      row :callback_url
      row :active
      row :min_amount
      row :max_amount
    end
  end

  form do |f|
    f.inputs do
      f.input :name
      f.input :gateway, as: :select, collection: ProviderAccount::GATEWAYS.keys, include_blank: false
      f.input :currency, as: :select, collection: Currency::CODES, include_blank: false
      f.input :base_url
      f.input :api_key, as: :password, hint: "Оставьте пустым, чтобы не менять"
      f.input :api_secret, as: :password, hint: "Оставьте пустым, чтобы не менять"
      f.input :active
      f.input :min_amount
      f.input :max_amount
    end
    f.actions
  end

  controller do
    def update
      %i[api_key api_secret].each { |k| params[:provider_account].delete(k) if params[:provider_account][k].blank? }
      super
    end
  end
end

ActiveAdmin.register RoutingRule do
  permit_params :provider_account_id, :direction, :country, :priority, :active
  includes :provider_account
  config.sort_order = "priority_asc"

  filter :direction, as: :select, collection: %w[payment payout]
  filter :country, as: :string

  form do |f|
    f.inputs do
      f.input :provider_account
      f.input :direction, as: :select, collection: %w[payment payout], include_blank: false
      f.input :country, as: :string, hint: "ISO-код, пусто означает любую страну"
      f.input :priority
      f.input :active
    end
    f.actions
  end
end
