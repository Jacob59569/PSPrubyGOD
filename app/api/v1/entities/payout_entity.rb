module API
  module V1
    module Entities
      class PayoutEntity < Grape::Entity
        format_with(:iso8601) { |time| time&.iso8601 }

        expose :id, :order_id
        expose :public_status, as: :status
        expose :amount, :fee_amount, :currency, :country, :error_code
        with_options(format_with: :iso8601) { expose :created_at, :paid_at }
      end
    end
  end
end
