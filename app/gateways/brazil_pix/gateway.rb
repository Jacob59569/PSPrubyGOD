module BrazilPix
  class Gateway < BaseGateway
    private

    def client = @client ||= Client.new(account)
    def mapper = @mapper ||= Mapper.new
    def webhook_parser = WebhookParser.new(account)

    def create_payment(attempt)
      client.create_charge(external_id: attempt.id, amount: attempt.amount, currency: attempt.currency,
                           callback_url: account.callback_url)
    end

    def create_payout(payout)
      client.create_transfer(external_id: payout.id, amount: payout.amount, currency: payout.currency,
                             pix_key: payout.destination, callback_url: account.callback_url)
    end

    def fetch(record) = record.is_a?(Payout) ? client.transfer(record.id) : client.charge(record.id)

    def fetch_settlements(date)
      client.settlements(date).fetch("items").map do |item|
        { external_id: item.fetch("external_id"), amount: item.fetch("amount") }
      end
    end
  end
end
