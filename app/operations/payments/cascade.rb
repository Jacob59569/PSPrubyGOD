module Payments
  # Пробует шлюзы по приоритету. К следующему переходит только после точного отказа:
  # при неизвестном исходе (таймаут, 5xx) клиент мог быть уже списан.
  # HTTP-запросы идут вне транзакций БД.
  class Cascade
    def call(payment)
      error_code = "no_route"

      accounts_for(payment).each do |account|
        # Попытка сохранена до запроса: вебхук может прийти раньше ответа, а процесс может упасть.
        attempt = payment.attempts.create!(provider_account: account)
        response = account.client_gateway.pay(attempt)
        ApplyStatus.new.call(attempt:, response:, source: :cascade)

        return payment unless attempt.reload.status_declined?

        error_code = attempt.error_code
        break unless response.cascadable
      end

      fail_payment(payment, error_code)
    end

    private

    def accounts_for(payment)
      RoutingRule.accounts_for(direction: "payment", currency: payment.currency, country: payment.country,
                               amount: payment.amount)
    end

    def fail_payment(payment, error_code)
      payment.with_lock do
        next unless payment.status_processing?

        payment.update!(status: :failed, error_code:)
        WebhookDelivery.enqueue_for(payment)
      end
      payment
    end
  end
end
