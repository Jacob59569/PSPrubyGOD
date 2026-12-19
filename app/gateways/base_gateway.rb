# Общий интерфейс шлюзов.
#
# Чтобы подключить провайдера, унаследуйтесь и определите:
#   client, mapper, webhook_parser,
#   create_payment(attempt), create_payout(payout), fetch(record), fetch_settlements(date)
# Первые три метода с сетью возвращают Hash провайдера, mapper превращает его в GatewayResponse.
class BaseGateway
  def initialize(account)
    @account = account
  end

  def pay(attempt) = submit { create_payment(attempt) }
  def payout(payout) = submit { create_payout(payout) }

  # Ошибка самого запроса статуса ничего не говорит о платеже, поэтому здесь нет :declined по HTTP-кодам.
  def check_status(record)
    mapper.response(fetch(record))
  rescue GatewayError::NotFound
    GatewayResponse.new(status: :not_found)
  rescue GatewayError, KeyError => e
    log(e)
    GatewayResponse.new(status: :unknown, error_code: "status_check_failed")
  end

  # Success(WebhookEvent) либо Failure(:invalid_signature | :invalid_payload)
  def parse_webhook(headers:, raw_body:) = webhook_parser.call(headers:, raw_body:)

  # Успешные операции провайдера за день (UTC): [{ external_id:, amount: }]
  def settlements(date) = fetch_settlements(date)

  private

  attr_reader :account

  def submit
    mapper.response(yield)
  rescue GatewayError::NotSent => e
    log(e)
    GatewayResponse.new(status: :declined, error_code: "provider_unavailable", cascadable: true)
  rescue GatewayError::Rejected => e
    mapper.rejection(e.code)
  rescue GatewayError::NotFound
    GatewayResponse.new(status: :declined, error_code: "provider_misconfigured", cascadable: true)
  rescue GatewayError, KeyError => e
    # Деньги могли уйти. Другой шлюз пробовать нельзя, исход выяснит опрос статуса.
    log(e)
    GatewayResponse.new(status: :unknown, error_code: "provider_outcome_unknown")
  end

  def log(error)
    Rails.logger.warn("[gateway] account=#{account.id} #{error.class}: #{error.message}")
  end
end
