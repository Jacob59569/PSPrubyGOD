# Ответ провайдера в наших терминах.
# status: :pending, :succeeded, :declined, :unknown (исход неизвестен), :not_found
GatewayResponse = Data.define(:status, :provider_reference, :amount, :currency, :error_code, :cascadable, :data) do
  def initialize(status:, provider_reference: nil, amount: nil, currency: nil, error_code: nil, cascadable: false, data: {})
    super
  end
end
