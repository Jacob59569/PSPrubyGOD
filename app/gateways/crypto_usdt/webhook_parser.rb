module CryptoUsdt
  # X-Webhook-Signature = HMAC-SHA512(secret, body). Повтор безвреден: обработка идемпотентна.
  class WebhookParser
    include Dry::Monads[:result]

    KINDS = { "invoice" => :payment, "withdrawal" => :payout }.freeze

    def initialize(account)
      @account = account
    end

    def call(headers:, raw_body:)
      expected = OpenSSL::HMAC.hexdigest("SHA512", @account.api_secret, raw_body)
      valid = ActiveSupport::SecurityUtils.secure_compare(expected, headers["x-webhook-signature"].to_s)
      return Failure(:invalid_signature) unless valid

      payload = ::Callbacks::CryptoUsdtContract.new.call(JSON.parse(raw_body))
      return Failure(:invalid_payload) if payload.failure?

      data = payload.to_h.stringify_keys
      Success(WebhookEvent.new(kind: KINDS.fetch(data["object"]), external_id: data["order_id"],
                               response: Mapper.new.response(data)))
    rescue JSON::ParserError, TypeError
      Failure(:invalid_payload)
    end
  end
end
