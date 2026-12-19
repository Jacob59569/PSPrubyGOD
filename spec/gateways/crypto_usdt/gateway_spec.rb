require "rails_helper"

RSpec.describe CryptoUsdt::Gateway do
  let(:account) { create(:provider_account, :usdt) }
  let(:merchant) { create(:merchant) }
  let(:attempt) do
    create(:payment_attempt, provider_account: account, payment: create(:payment, merchant:, amount: 12_500_000, currency: "USDT"))
  end

  it "передаёт сумму десятичной строкой и возвращает адрес" do
    stub_request(:post, "#{account.base_url}invoices").with(body: hash_including("amount" => "12.500000"))
      .to_return(status: 201, body: { uid: "u1", state: "new", asset: "USDT", address: "Taddr", network: "TRC20" }.to_json)
    expect(described_class.new(account).pay(attempt))
      .to have_attributes(status: :pending, data: { "address" => "Taddr", "network" => "TRC20" })
  end

  it "недоплата уходит на разбор" do
    merchant.balances.create!(currency: "USDT")
    body = { object: "invoice", uid: "u1", order_id: attempt.id, state: "underpaid", asset: "USDT",
             received_amount: "12.499999" }.to_json
    headers = { "x-webhook-signature" => OpenSSL::HMAC.hexdigest("SHA512", "secret", body) }

    expect(Payments::HandleCallback.new.call(account:, headers:, raw_body: body)).to be_success
    expect(attempt.payment.reload).to have_attributes(status: "needs_review", error_code: "amount_mismatch")
    expect(balance_of(merchant, "USDT")).to eq 0
  end

  it "отклоняет неверную подпись" do
    result = described_class.new(account).parse_webhook(headers: { "x-webhook-signature" => "bad" }, raw_body: "{}")
    expect(result.failure).to eq :invalid_signature
  end
end
