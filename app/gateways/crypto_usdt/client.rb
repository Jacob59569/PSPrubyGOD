module CryptoUsdt
  # Подпись: Authorization-Signature = HMAC-SHA512(secret, path + body)
  class Client < BaseClient
    def create_invoice(payload) = post("invoices", payload)
    def create_withdrawal(payload) = post("withdrawals", payload)
    def invoice(order_id) = get("invoices/#{order_id}")
    def withdrawal(order_id) = get("withdrawals/#{order_id}")
    def settlements(date) = get("settlements/#{date.iso8601}")

    private

    def auth_headers(_method, path, body)
      {
        "X-Access-Key" => account.api_key,
        "Authorization-Signature" => OpenSSL::HMAC.hexdigest("SHA512", account.api_secret, path + body)
      }
    end

    def error_code(body) = body["reason"] || "unknown"
  end
end
