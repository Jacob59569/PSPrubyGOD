# HTTP-транспорт шлюзов. Наследник определяет auth_headers и error_code.
class BaseClient
  OPEN_TIMEOUT = 5
  READ_TIMEOUT = 20

  # Соединение не установлено, значит провайдер запроса не видел.
  NOT_SENT = [Errno::ECONNREFUSED, Errno::EHOSTUNREACH, Errno::ENETUNREACH, SocketError, Net::OpenTimeout].freeze

  def initialize(account)
    @account = account
  end

  private

  attr_reader :account

  def post(path, payload) = request(:post, path, payload.to_json)
  def get(path) = request(:get, path, "")

  def request(method, path, body)
    response = connection.run_request(method, path, body.presence, headers_for(method, path, body))
    handle(response)
  rescue Faraday::TimeoutError => e
    raise GatewayError::UnknownOutcome, e.message
  rescue Faraday::Error => e
    raise GatewayError::NotSent, e.message if NOT_SENT.any? { |klass| e.wrapped_exception.is_a?(klass) }

    raise GatewayError::UnknownOutcome, e.message
  end

  def handle(response)
    case response.status
    when 200..299 then parse(response.body) || raise(GatewayError::UnknownOutcome, "unreadable body")
    when 404 then raise GatewayError::NotFound, "404"
    when 401, 403 then raise GatewayError::Rejected, "provider_auth_error"
    when 429 then raise GatewayError::Rejected, "rate_limited"
    when 408, 409, 500.. then raise GatewayError::UnknownOutcome, "HTTP #{response.status}"
    else raise GatewayError::Rejected, error_code(parse(response.body) || {})
    end
  end

  def parse(body)
    parsed = JSON.parse(body)
    parsed.is_a?(Hash) ? parsed : nil
  rescue JSON::ParserError
    nil
  end

  def headers_for(method, path, body)
    { "Content-Type" => "application/json", "Accept" => "application/json" }.merge(auth_headers(method, path, body))
  end

  def connection
    @connection ||= Faraday.new(url: account.base_url) do |f|
      f.options.open_timeout = OPEN_TIMEOUT
      f.options.timeout = READ_TIMEOUT
    end
  end
end
