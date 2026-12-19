class GatewayError < StandardError
  # Запрос точно не дошёл до провайдера.
  class NotSent < GatewayError; end

  # Запрос мог быть исполнен: таймаут чтения, обрыв, 5xx, нечитаемый ответ.
  class UnknownOutcome < GatewayError; end

  class NotFound < GatewayError; end

  # Провайдер явно отказал.
  class Rejected < GatewayError
    attr_reader :code

    def initialize(code)
      @code = code.to_s
      super("rejected: #{@code}")
    end
  end
end
