module Payments
  # Входящий вебхук провайдера: проверка подписи -> поиск операции -> смена статуса.
  # Баланс и уведомление мерчанта меняются внутри ApplyStatus, в той же транзакции.
  class HandleCallback < ApplicationOperation
    def call(account:, headers:, raw_body:)
      event = yield account.client_gateway.parse_webhook(headers:, raw_body:)

      # Ищем только среди операций этого аккаунта: чужой провайдер не может подтвердить платёж.
      if event.kind == :payment
        attempt = account.payment_attempts.find_by(id: event.external_id)
        return Failure(:not_found) if attempt.nil?

        ApplyStatus.new.call(attempt:, response: event.response, source: :callback)
      else
        payout = account.payouts.find_by(id: event.external_id)
        return Failure(:not_found) if payout.nil?

        ::Payouts::ApplyStatus.new.call(payout:, response: event.response)
      end
      Success()
    end
  end
end
