# Одна попытка провести платёж через конкретного провайдера. Её id уходит провайдеру как external_id.
class PaymentAttempt < ApplicationRecord
  include Pollable

  STATUSES = %w[sent pending unknown succeeded declined needs_review].freeze

  belongs_to :payment
  belongs_to :provider_account

  enum :status, STATUSES.index_with(&:itself), prefix: true

  delegate :amount, :currency, to: :payment
end
