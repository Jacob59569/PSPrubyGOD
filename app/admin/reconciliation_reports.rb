ActiveAdmin.register ReconciliationReport do
  actions :index, :show
  includes :provider_account
  config.sort_order = "date_desc"
  filter :date

  index do
    id_column
    column :date
    column(:source) { |r| r.provider_account&.name || "Балансы и журнал" }
    column :checked_count
    column(:issues) { |r| r.discrepancies.size }
  end
end
