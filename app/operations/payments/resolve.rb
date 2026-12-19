module Payments
  # Ручное решение поддержки по зависшему или спорному платежу. Деньги двигаются через журнал.
  class Resolve < ApplicationOperation
    def call(payment:, status:)
      payment.with_lock do
        next Failure(:not_resolvable) unless payment.status_pending? || payment.status_needs_review?

        attempt = payment.attempts.where(status: Pollable::OPEN_STATUSES + ["needs_review"]).last
        case status.to_s
        when "succeeded"
          attempt&.update!(status: :succeeded)
          Settle.new.call(payment)
        when "failed"
          attempt&.update!(status: :declined, error_code: "manually_failed")
          payment.update!(status: :failed, error_code: "manually_failed")
          WebhookDelivery.enqueue_for(payment)
        else
          next Failure(:invalid_status)
        end
        Success(payment)
      end
    end
  end
end
