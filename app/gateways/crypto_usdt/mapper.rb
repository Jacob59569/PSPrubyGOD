module CryptoUsdt
  # Провайдер считает в десятичных строках ("12.500000"), мы в минорных единицах.
  class Mapper
    STATUSES = {
      "new" => :pending,
      "confirming" => :pending,
      "completed" => :succeeded,
      # Клиент прислал другую сумму. Отдаём факт как есть, расхождение уйдёт на ручной разбор.
      "underpaid" => :succeeded,
      "overpaid" => :succeeded,
      "expired" => :declined,
      "cancelled" => :declined
    }.freeze

    ERRORS = {
      "maintenance" => ["provider_unavailable", true],
      "provider_auth_error" => ["provider_auth_error", true],
      "rate_limited" => ["provider_rate_limited", true],
      "bad_address" => ["invalid_destination", false],
      "sanctioned_address" => ["fraud_suspected", false],
      "expired" => ["expired", false]
    }.freeze

    def response(data)
      status = STATUSES.fetch(data.fetch("state"), :unknown)
      return rejection(data["reason"] || data["state"], reference: data["uid"]) if status == :declined

      GatewayResponse.new(
        status:, provider_reference: data.fetch("uid"), currency: data["asset"],
        amount: Currency.to_minor(data["received_amount"], "USDT"),
        data: data.slice("address", "network")
      )
    end

    def rejection(code, reference: nil)
      error_code, cascadable = ERRORS.fetch(code, ["provider_declined", false])
      GatewayResponse.new(status: :declined, provider_reference: reference, error_code:, cascadable:)
    end
  end
end
