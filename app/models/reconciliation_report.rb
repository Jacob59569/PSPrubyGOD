class ReconciliationReport < ApplicationRecord
  belongs_to :provider_account, optional: true

  def self.ransackable_attributes(_auth = nil) = %w[date]
  def self.ransackable_associations(_auth = nil) = []
end
