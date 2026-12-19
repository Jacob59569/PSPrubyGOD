# processing   - идёт каскад, статусом владеет Payments::Cascade
# pending      - провайдер принял платёж, ждём клиента или вебхук
# succeeded    - деньги получены и зачислены мерчанту
# failed       - все шлюзы отказали, либо платёж истёк
# needs_review - данные провайдера расходятся с нашими, решает человек
class Payment < ApplicationRecord
  STATUSES = %w[processing pending succeeded failed needs_review].freeze

  belongs_to :merchant
  has_many :attempts, class_name: "PaymentAttempt", dependent: :restrict_with_error
  has_many :ledger_entries, as: :reference, dependent: :restrict_with_error
  has_many :webhook_deliveries, as: :subject, dependent: :restrict_with_error

  encrypts :customer_email
  enum :status, STATUSES.index_with(&:itself), prefix: true

  def self.ransackable_attributes(_auth = nil) = %w[id order_id status currency amount merchant_id created_at]
  def self.ransackable_associations(_auth = nil) = %w[merchant]

  def balance = merchant.balances.find_by!(currency:)
end
