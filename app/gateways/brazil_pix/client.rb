module BrazilPix
  # Подпись: X-Signature = HMAC-SHA256(secret, "timestamp.METHOD.path.body")
  class Client < BaseClient
    def create_charge(payload) = post("v1/charges", payload)
    def create_transfer(payload) = post("v1/transfers", payload)
    def charge(external_id) = get("v1/charges/#{external_id}")
    def transfer(external_id) = get("v1/transfers/#{external_id}")
    def settlements(date) = get("v1/settlements/#{date.iso8601}")

    private

    def auth_headers(method, path, body)
      timestamp = Time.now.to_i.to_s
      signed = [timestamp, method.to_s.upcase, path, body].join(".")
      {
        "X-Api-Key" => account.api_key,
        "X-Timestamp" => timestamp,
        "X-Signature" => OpenSSL::HMAC.hexdigest("SHA256", account.api_secret, signed)
      }
    end

    def error_code(body) = body.dig("error", "code") || "UNKNOWN"
  end
end
