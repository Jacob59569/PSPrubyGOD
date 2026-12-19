# Счёт мерчанта в одной валюте. Наличие записи означает, что валюта мерчанту подключена.
# amount меняет только Ledger::UpdateBalance.
class Balance < ApplicationRecord
  belongs_to :merchant
  has_many :ledger_entries, dependent: :restrict_with_error

  validates :currency, inclusion: { in: Currency::CODES }, uniqueness: { scope: :merchant_id }
  validates :max_payment_amount, :max_payout_amount,
            numericality: { only_integer: true, greater_than: 0 }, allow_nil: true
end
