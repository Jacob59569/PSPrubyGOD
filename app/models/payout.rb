# Деньги списываются с баланса при создании выплаты и возвращаются, если провайдер точно отказал.
class Payout < ApplicationRecord
  include Pollable

  STATUSES = %w[sent pending unknown succeeded failed needs_review].freeze

  belongs_to :merchant
  belongs_to :provider_account
  has_many :ledger_entries, as: :reference, dependent: :restrict_with_error
  has_many :webhook_deliveries, as: :subject, dependent: :restrict_with_error

  encrypts :destination
  enum :status, STATUSES.index_with(&:itself), prefix: true

  def self.ransackable_attributes(_auth = nil) = %w[id order_id status currency amount merchant_id created_at]
  def self.ransackable_associations(_auth = nil) = %w[merchant]

  def balance = merchant.balances.find_by!(currency:)

  # Списаны ли сейчас деньги под эту выплату.
  def funds_debited? = ledger_entries.sum(:amount).negative?

  # Мерчанту не важно, отправлен запрос или уже подтверждён: для него выплата в обработке.
  def public_status = open? ? "pending" : status
end
