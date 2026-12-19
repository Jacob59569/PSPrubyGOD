require "rails_helper"

# Настоящие параллельные соединения, поэтому без транзакционных фикстур.
RSpec.describe "Параллельные операции", type: :model do
  self.use_transactional_tests = false

  after do
    [WebhookDelivery, LedgerEntry, PaymentAttempt, Payment, Payout, RoutingRule, ProviderAccount, Balance, Merchant]
      .each(&:delete_all)
  end

  def in_threads(count)
    gate = Queue.new
    threads = Array.new(count) do |index|
      Thread.new do
        gate.pop
        ActiveRecord::Base.connection_pool.with_connection { yield index }
      end
    end
    count.times { gate << true }
    threads.map(&:value)
  end

  it "выплаты не тратят больше, чем есть на балансе" do
    merchant = create(:merchant, brl: 10_100)
    account = create(:provider_account)
    route(account, direction: "payout")
    stub_request(:post, "#{account.base_url}v1/transfers").to_return(status: 201, body: charge_body(status: "PROCESSING"))

    results = in_threads(5) do |index|
      Payouts::Create.new.call(merchant: Merchant.find(merchant.id), idempotency_key: "k#{index}",
                               params: { order_id: "o", amount: 5_000, currency: "BRL", destination: "pix" })
    end

    expect(results.count(&:success?)).to eq 2
    expect(results.select(&:failure?).map(&:failure)).to all(eq [:insufficient_funds])
    expect(balance_of(merchant)).to eq 0
  end

  it "один Idempotency-Key создаёт один платёж" do
    merchant = create(:merchant)
    account = create(:provider_account)
    route(account)
    charge = stub_charge(account, status: 201, body: charge_body)

    results = in_threads(5) do
      Payments::Create.new.call(merchant: Merchant.find(merchant.id), idempotency_key: "same",
                                params: { order_id: "o", amount: 10_000, currency: "BRL" })
    end

    expect(results).to all(be_success)
    expect(Payment.count).to eq 1
    expect(charge).to have_been_requested.once
  end

  it "одновременные вебхуки зачисляют деньги один раз" do
    merchant = create(:merchant)
    attempt = create(:payment_attempt, payment: create(:payment, merchant:))

    in_threads(5) do
      Payments::ApplyStatus.new.call(attempt: PaymentAttempt.find(attempt.id), response: succeeded(10_000), source: :callback)
    end

    expect(balance_of(merchant)).to eq 9_650
    expect(WebhookDelivery.count).to eq 1
  end
end
