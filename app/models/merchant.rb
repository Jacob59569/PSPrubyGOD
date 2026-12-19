class Merchant < ApplicationRecord
  has_many :balances, dependent: :restrict_with_error
  has_many :payments, dependent: :restrict_with_error
  has_many :payouts, dependent: :restrict_with_error
  has_many :webhook_deliveries, dependent: :restrict_with_error

  accepts_nested_attributes_for :balances

  encrypts :webhook_secret

  # Ключ в открытом виде доступен только в момент генерации, в БД лежит SHA-256.
  attr_reader :api_key

  validates :name, presence: true
  validates :payment_fee_bps, :payout_fee_bps, numericality: { only_integer: true, in: 0..10_000 }

  before_validation :generate_credentials, on: :create

  def self.digest(key) = Digest::SHA256.hexdigest(key)

  def self.authenticate(key)
    key.present? ? find_by(api_key_digest: digest(key)) : nil
  end

  def self.ransackable_attributes(_auth = nil) = %w[name active created_at]
  def self.ransackable_associations(_auth = nil) = []

  def rotate_api_key
    @api_key = "sk_#{SecureRandom.hex(24)}"
    self.api_key_digest = self.class.digest(@api_key)
    @api_key
  end

  def payment_fee(amount) = fee(amount, payment_fee_bps)
  def payout_fee(amount) = fee(amount, payout_fee_bps)

  private

  # Округление до ближайшей минорной единицы, половина вверх. Только целые числа.
  def fee(amount, bps) = ((amount * bps) + 5_000) / 10_000

  def generate_credentials
    rotate_api_key if api_key_digest.blank?
    self.webhook_secret ||= "whsec_#{SecureRandom.hex(24)}"
  end
end
