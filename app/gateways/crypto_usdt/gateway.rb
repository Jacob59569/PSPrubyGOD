module CryptoUsdt
  class Gateway < BaseGateway
    private

    def client = @client ||= Client.new(account)
    def mapper = @mapper ||= Mapper.new
    def webhook_parser = WebhookParser.new(account)

    def create_payment(attempt)
      client.create_invoice(order_id: attempt.id, amount: decimal(attempt), asset: "USDT", network: "TRC20",
                            callback_url: account.callback_url)
    end

    def create_payout(payout)
      client.create_withdrawal(order_id: payout.id, amount: decimal(payout), asset: "USDT", network: "TRC20",
                               address: payout.destination, callback_url: account.callback_url)
    end

    def fetch(record) = record.is_a?(Payout) ? client.withdrawal(record.id) : client.invoice(record.id)

    def fetch_settlements(date)
      client.settlements(date).fetch("items").map do |item|
        { external_id: item.fetch("order_id"), amount: Currency.to_minor(item.fetch("amount"), "USDT") }
      end
    end

    def decimal(record) = Currency.to_decimal_string(record.amount, "USDT")
  end
end
