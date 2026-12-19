module API
  module V1
    class Base < Grape::API
      version "v1", using: :path
      format :json
      default_format :json

      # Код ошибки операции => HTTP-статус и текст.
      ERRORS = {
        validation_failed: [422, "Request validation failed"],
        idempotency_conflict: [409, "Idempotency-Key was already used with different parameters"],
        currency_not_enabled: [422, "Currency is not enabled for this merchant"],
        amount_limit_exceeded: [422, "Amount exceeds the merchant limit"],
        insufficient_funds: [422, "Insufficient funds"],
        no_route: [422, "No provider is available for this request"]
      }.freeze

      helpers do
        attr_reader :current_merchant

        def authenticate_merchant!
          key = headers["authorization"].to_s[/\ABearer (\S+)\z/, 1]
          @current_merchant = Merchant.authenticate(key)
          api_error!(401, :unauthorized, "Invalid API key") if @current_merchant.nil?
          api_error!(403, :merchant_disabled, "Merchant is disabled") unless @current_merchant.active?
        end

        def idempotency_key!
          key = headers["idempotency-key"].to_s
          return key if key.length.between?(1, 255)

          api_error!(400, :idempotency_key_required, "Idempotency-Key header is required (1-255 characters)")
        end

        def api_error!(http_status, code, message, details = nil)
          error!({ error: { code:, message:, details: }.compact }, http_status)
        end

        # Запускает операцию создания: 201 для новой записи, 200 для повтора.
        def create_with(operation, entity)
          result = operation.call(merchant: current_merchant, params: params.to_h.deep_symbolize_keys,
                                  idempotency_key: idempotency_key!)
          if result.success?
            status(result.value![:replayed] ? 200 : 201)
            present result.value![:record], with: entity
          else
            code, details = result.failure
            http_status, message = ERRORS.fetch(code)
            api_error!(http_status, code, message, details)
          end
        end
      end

      rescue_from ActiveRecord::RecordNotFound do
        error!({ error: { code: "not_found", message: "Resource not found" } }, 404)
      end

      rescue_from Grape::Exceptions::Base do |e|
        error!({ error: { code: "bad_request", message: e.message } }, e.status || 400)
      end

      rescue_from :all do |e|
        Rails.error.report(e, handled: false)
        Rails.logger.error("#{e.class}: #{e.message}\n#{e.backtrace&.first(15)&.join("\n")}")
        error!({ error: { code: "internal_error", message: "Internal server error" } }, 500)
      end

      mount API::V1::Payments
      mount API::V1::Payouts
      mount API::V1::Balances
      mount API::V1::Callbacks

      route :any, "*path" do
        api_error!(404, :not_found, "Resource not found")
      end
    end
  end
end
