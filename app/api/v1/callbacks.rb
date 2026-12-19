module API
  module V1
    # Авторизация здесь по подписи провайдера, а не по ключу мерчанта.
    class Callbacks < Grape::API
      ERRORS = { invalid_signature: 401, invalid_payload: 422, not_found: 404 }.freeze

      desc "Вебхук провайдера"
      post "callbacks/:account_id" do
        # Отключённый аккаунт всё равно может присылать итоги старых платежей.
        account = ProviderAccount.find(params[:account_id])
        result = ::Payments::HandleCallback.new.call(
          account:, headers: headers.transform_keys(&:downcase), raw_body: env[Grape::Env::API_REQUEST_INPUT].to_s
        )
        api_error!(ERRORS.fetch(result.failure), result.failure, "Callback rejected") if result.failure?

        status 200
        { received: true }
      end
    end
  end
end
