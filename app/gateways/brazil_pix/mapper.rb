module BrazilPix
  # Переводит статусы и коды ошибок провайдера в наши.
  class Mapper
    STATUSES = {
      "WAITING_PAYMENT" => :pending,
      "PROCESSING" => :pending,
      "PAID" => :succeeded,
      "EXPIRED" => :declined,
      "REJECTED" => :declined
    }.freeze

    # true: есть смысл попробовать другой шлюз. Антифрод и ошибки данных не каскадируем.
    ERRORS = {
      "LIMIT_EXCEEDED" => ["provider_limit_exceeded", true],
      "BANK_UNAVAILABLE" => ["provider_unavailable", true],
      "provider_auth_error" => ["provider_auth_error", true],
      "rate_limited" => ["provider_rate_limited", true],
      "FRAUD_SUSPECTED" => ["fraud_suspected", false],
      "INVALID_PIX_KEY" => ["invalid_destination", false],
      "EXPIRED" => ["expired", false]
    }.freeze

    def response(data)
      # Незнакомый статус безопаснее считать неизвестным исходом, чем отказом.
      status = STATUSES.fetch(data.fetch("status"), :unknown)
      return rejection(data["error_code"] || data["status"], reference: data["id"]) if status == :declined

      GatewayResponse.new(
        status:, provider_reference: data.fetch("id"), amount: data["amount"], currency: data["currency"],
        data: data.slice("qr_code", "expires_at")
      )
    end

    def rejection(code, reference: nil)
      error_code, cascadable = ERRORS.fetch(code, ["provider_declined", false])
      GatewayResponse.new(status: :declined, provider_reference: reference, error_code:, cascadable:)
    end
  end
end
