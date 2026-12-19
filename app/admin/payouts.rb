ActiveAdmin.register Payout do
  actions :index, :show
  includes :merchant
  config.sort_order = "created_at_desc"

  filter :id_eq, label: "ID"
  filter :order_id
  filter :merchant
  filter :status, as: :select, collection: Payout::STATUSES
  filter :created_at

  index do
    id_column
    column :merchant
    column :order_id
    column(:amount) { |p| "#{Currency.to_decimal_string(p.amount, p.currency)} #{p.currency}" }
    column(:status) { |p| status_tag p.status }
    column :error_code
    column :created_at
  end

  show do
    attributes_table do
      row :id
      row :merchant
      row :order_id
      row :provider_account
      row :destination
      row(:amount) { |p| "#{Currency.to_decimal_string(p.amount, p.currency)} #{p.currency}" }
      row(:fee) { |p| "#{Currency.to_decimal_string(p.fee_amount, p.currency)} #{p.currency}" }
      row(:status) { |p| status_tag p.status }
      row :error_code
      row :created_at
      row :paid_at
    end
    panel "Движения по балансу" do
      table_for payout.ledger_entries.order(:id) do
        column :entry_type
        column :amount
        column :balance_after
        column :created_at
      end
    end
    panel "Уведомления мерчанту" do
      table_for payout.webhook_deliveries.order(:created_at) do
        column :event_type
        column(:status) { |d| status_tag d.status }
        column :attempts_count
        column :last_error
      end
    end
  end

  %w[succeeded failed].each do |status|
    action_item :"mark_#{status}", only: :show, if: -> { payout.open? || payout.status_needs_review? } do
      link_to "Пометить #{status}", resolve_admin_payout_path(payout, status:),
              method: :put, data: { confirm: "Перевести выплату в #{status}? Баланс мерчанта изменится соответственно." }
    end
  end

  member_action :resolve, method: :put do
    result = Payouts::Resolve.new.call(payout: resource, status: params[:status])
    Rails.logger.info("[admin] payout=#{resource.id} resolve=#{params[:status]} success=#{result.success?}")
    message = result.success? ? { notice: "Статус изменён" } : { alert: "Отклонено: #{result.failure}" }
    redirect_to admin_payout_path(resource), message
  end
end
