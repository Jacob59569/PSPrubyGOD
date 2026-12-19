# Outbox уведомлений мерчанту. Запись создаётся в одной транзакции со сменой статуса,
# поэтому уведомление не потеряется, даже если Redis недоступен: его подберёт EnqueueDueWorkJob.
class WebhookDelivery < ApplicationRecord
  MAX_ATTEMPTS = 15
  LEASE = 2.minutes

  belongs_to :merchant
  belongs_to :subject, polymorphic: true

  enum :status, %w[pending delivered failed].index_with(&:itself), prefix: true

  scope :due, -> { status_pending.where(next_attempt_at: ..Time.current) }

  def self.ransackable_attributes(_auth = nil) = %w[status event_type created_at]
  def self.ransackable_associations(_auth = nil) = []

  def self.enqueue_for(subject)
    url = subject.notification_url.presence || subject.merchant.webhook_url.presence
    return if url.nil?

    kind = subject.model_name.singular
    entity = "API::V1::Entities::#{subject.class.name}Entity".constantize
    delivery = create!(
      merchant: subject.merchant, subject:, url:,
      event_type: "#{kind}.#{subject.status}",
      payload: entity.represent(subject).as_json,
      next_attempt_at: Time.current
    )
    ActiveRecord.after_all_transactions_commit { delivery.enqueue_now }
  end

  # Деньги уже проведены, поэтому сбой очереди не должен ронять запрос: доставку подберёт EnqueueDueWorkJob.
  def enqueue_now
    SendMerchantWebhookJob.perform_later(self)
  rescue StandardError => e
    Rails.logger.error("[webhook] delivery=#{id} enqueue failed: #{e.class}: #{e.message}")
  end

  def claim
    with_lock do
      next false unless status_pending? && next_attempt_at <= Time.current

      update!(attempts_count: attempts_count + 1, next_attempt_at: LEASE.from_now)
      true
    end
  end

  def mark_delivered!(code)
    update!(status: :delivered, response_code: code, last_error: nil, delivered_at: Time.current, next_attempt_at: nil)
  end

  def mark_attempt_failed!(error, code: nil)
    exhausted = attempts_count >= MAX_ATTEMPTS
    delay = [30.seconds * (2**(attempts_count - 1)), 6.hours].min
    update!(status: exhausted ? :failed : :pending, response_code: code, last_error: error.to_s.truncate(250),
            next_attempt_at: exhausted ? nil : delay.from_now)
  end

  # Формат заголовка: t=<unix time>,v1=<HMAC-SHA256 от "t.body">
  def signature(body, timestamp)
    digest = OpenSSL::HMAC.hexdigest("SHA256", merchant.webhook_secret, "#{timestamp}.#{body}")
    "t=#{timestamp},v1=#{digest}"
  end
end
