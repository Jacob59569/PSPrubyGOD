# Журнал движений. Записи только добавляются.
class LedgerEntry < ApplicationRecord
  TYPES = %w[
    payment payment_fee
    payout payout_fee
    payout_reversal payout_fee_reversal
    payout_redebit payout_fee_redebit
  ].freeze

  belongs_to :balance
  belongs_to :reference, polymorphic: true

  validates :entry_type, inclusion: { in: TYPES }

  def self.ransackable_attributes(_auth = nil) = %w[entry_type created_at reference_id]
  def self.ransackable_associations(_auth = nil) = []

  def readonly? = persisted?
end
