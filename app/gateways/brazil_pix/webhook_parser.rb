module BrazilPix
  # X-Signature = HMAC-SHA256(secret, "timestamp.body"), X-Timestamp защищает от повтора старых запросов.
  class WebhookParser
    include Dry::Monads[:result]

    TOLERANCE = 5.minutes
    KINDS = { "charge" => :payment, "transfer" => :payout }.freeze

    def initialize(account)
      @account = account
    end

    def call(headers:, raw_body:)
      return Failure(:invalid_signature) unless authentic?(headers, raw_body)

      payload = ::Callbacks::BrazilPixContract.new.call(JSON.parse(raw_body))
      return Failure(:invalid_payload) if payload.failure?

      data = payload[:data].stringify_keys
      Success(WebhookEvent.new(kind: KINDS.fetch(payload[:type]), external_id: data["external_id"],
                               response: Mapper.new.response(data)))
    rescue JSON::ParserError, TypeError
      Failure(:invalid_payload)
    end

    private

    def authentic?(headers, raw_body)
      timestamp = headers["x-timestamp"].to_s
      return false unless (Time.now.to_i - timestamp.to_i).abs <= TOLERANCE

      expected = OpenSSL::HMAC.hexdigest("SHA256", @account.api_secret, "#{timestamp}.#{raw_body}")
      ActiveSupport::SecurityUtils.secure_compare(expected, headers["x-signature"].to_s)
    end
  end
end
