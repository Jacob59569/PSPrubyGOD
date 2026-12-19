# Раз в минуту подбирает всё, чему пора выполниться. Состояние хранится в PostgreSQL,
# поэтому перезапуск или потеря Redis ничего не теряет.
class EnqueueDueWorkJob < ApplicationJob
  queue_as :critical

  BATCH = 500
  ABANDONED_AFTER = 15.minutes

  def perform
    PaymentAttempt.due_for_poll.limit(BATCH).each { |attempt| PollPaymentStatusJob.perform_later(attempt) }
    Payout.due_for_poll.limit(BATCH).each { |payout| PollPaymentStatusJob.perform_later(payout) }
    WebhookDelivery.due.limit(BATCH).each { |delivery| SendMerchantWebhookJob.perform_later(delivery) }
    fail_abandoned_payments
  end

  private

  # Процесс упал между попытками каскада: открытых попыток нет, двигать платёж некому.
  def fail_abandoned_payments
    Payment.status_processing.where(created_at: ...ABANDONED_AFTER.ago).limit(BATCH).each do |payment|
      payment.with_lock do
        next if !payment.status_processing? || payment.attempts.any?(&:open?)

        payment.update!(status: :failed, error_code: "interrupted")
        WebhookDelivery.enqueue_for(payment)
      end
    end
  end
end
