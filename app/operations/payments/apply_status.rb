module Payments
  # Применяет ответ провайдера к попытке и платежу. Через него идут каскад, вебхуки и опрос,
  # поэтому он идемпотентен и не зависит от порядка прихода событий.
  #
  # Порядок блокировок: payment -> balance.
  # source: :cascade, :callback или :poll
  class ApplyStatus
    def call(attempt:, response:, source:)
      payment = attempt.payment
      payment.with_lock do
        attempt.reload
        attempt.update!(provider_reference: response.provider_reference) if response.provider_reference

        case response.status
        when :succeeded then succeed(payment, attempt, response)
        when :declined then decline(payment, attempt, response, source)
        when :pending, :unknown then wait(payment, attempt, response, source)
        end
      end
      payment
    end

    private

    def succeed(payment, attempt, response)
      return if attempt.status_succeeded? || attempt.status_needs_review?
      return review(payment, attempt, "amount_mismatch") unless matches?(payment, response)
      # Платёж уже оплачен через другую попытку: вторую сумму не зачисляем молча.
      return attempt.update!(status: :needs_review, error_code: "duplicate_payment") if payment.status_succeeded?

      # Успех после отказа тоже засчитываем: деньги пришли.
      attempt.update!(status: :succeeded, error_code: nil)
      Settle.new.call(payment)
    end

    def decline(payment, attempt, response, source)
      return unless attempt.open?

      attempt.update!(status: :declined, error_code: response.error_code)
      # Пока идёт каскад, судьбу платежа решает он.
      return unless payment.status_pending? || (source == :poll && payment.status_processing?)

      payment.update!(status: :failed, error_code: response.error_code)
      WebhookDelivery.enqueue_for(payment)
    end

    def wait(payment, attempt, response, source)
      return unless attempt.open?

      # pending не откатываем в unknown: неудачный опрос не отменяет того, что мы уже знаем.
      unless response.status == :unknown && attempt.status_pending?
        attempt.update!(status: response.status, error_code: response.error_code)
      end
      payment.payment_data = response.data if response.data.present?
      payment.status = :pending if payment.status_processing? && source != :callback
      payment.save!
    end

    def review(payment, attempt, error_code)
      attempt.update!(status: :needs_review, error_code:)
      return if payment.status_succeeded?

      payment.update!(status: :needs_review, error_code:)
      WebhookDelivery.enqueue_for(payment)
    end

    def matches?(payment, response)
      response.amount == payment.amount && response.currency == payment.currency
    end
  end
end
