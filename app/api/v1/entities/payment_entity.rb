module API
  module V1
    module Entities
      class PaymentEntity < Grape::Entity
        format_with(:iso8601) { |time| time&.iso8601 }

        expose :id, :order_id, :status, :amount, :fee_amount, :currency, :country, :error_code
        expose :payment_data, :return_url
        with_options(format_with: :iso8601) { expose :created_at, :paid_at }
      end
    end
  end
end
