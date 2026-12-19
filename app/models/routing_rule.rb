class RoutingRule < ApplicationRecord
  belongs_to :provider_account

  validates :direction, inclusion: { in: %w[payment payout] }
  validates :country, format: { with: /\A[A-Z]{2}\z/ }, allow_nil: true
  validates :priority, numericality: { only_integer: true }

  normalizes :country, with: ->(value) { value.strip.upcase.presence }

  def self.ransackable_attributes(_auth = nil) = %w[direction country priority active]
  def self.ransackable_associations(_auth = nil) = []

  # Подходящие аккаунты провайдеров в порядке приоритета, без повторов.
  def self.accounts_for(direction:, currency:, country:, amount:)
    includes(:provider_account)
      .joins(:provider_account)
      .where(active: true, direction:, country: [country, nil].uniq)
      .where(provider_accounts: { active: true, currency: })
      .where("provider_accounts.min_amount IS NULL OR provider_accounts.min_amount <= ?", amount)
      .where("provider_accounts.max_amount IS NULL OR provider_accounts.max_amount >= ?", amount)
      .order(:priority, :created_at)
      .map(&:provider_account).uniq
  end
end
