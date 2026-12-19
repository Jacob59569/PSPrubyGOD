class ProviderAccount < ApplicationRecord
  GATEWAYS = { "brazil_pix" => "BrazilPix::Gateway", "crypto_usdt" => "CryptoUsdt::Gateway" }.freeze

  has_many :routing_rules, dependent: :destroy
  has_many :payment_attempts, dependent: :restrict_with_error
  has_many :payouts, dependent: :restrict_with_error

  encrypts :api_key, :api_secret

  validates :name, :base_url, :api_key, :api_secret, presence: true
  validates :gateway, inclusion: { in: GATEWAYS.keys }
  validates :currency, inclusion: { in: Currency::CODES }

  def self.ransackable_attributes(_auth = nil) = %w[name gateway currency active]
  def self.ransackable_associations(_auth = nil) = []

  def client_gateway = GATEWAYS.fetch(gateway).constantize.new(self)

  def callback_url = "#{Rails.configuration.x.public_base_url}/api/v1/callbacks/#{id}"
end
