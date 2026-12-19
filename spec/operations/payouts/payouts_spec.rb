require "rails_helper"

RSpec.describe "Выплаты", type: :model do
  let(:merchant) { create(:merchant, brl: 10_000) }
  let(:account) { create(:provider_account) }
  let(:url) { "#{account.base_url}v1/transfers" }

  before { route(account, direction: "payout") }

  def create_payout(amount: 5_000, key: "k1")
    Payouts::Create.new.call(merchant:, idempotency_key: key,
                             params: { order_id: "o", amount:, currency: "BRL", destination: "user@example.com" })
  end

  def accepted = stub_request(:post, url).to_return(status: 201, body: charge_body(status: "PROCESSING", amount: 5_000))
  def apply(payout, response) = Payouts::ApplyStatus.new.call(payout:, response:)

  it "списывает сумму и комиссию сразу" do
    accepted
    payout = create_payout.value![:record]
    expect(payout.status).to eq "pending"
    expect(balance_of(merchant)).to eq 4_950
  end

  it "возвращает деньги при точном отказе, один раз" do
    stub_request(:post, url).to_return(status: 422, body: { error: { code: "INVALID_PIX_KEY" } }.to_json)
    payout = create_payout.value![:record]
    expect(payout).to have_attributes(status: "failed", error_code: "invalid_destination")
    apply(payout, declined)
    expect(balance_of(merchant)).to eq 10_000
  end

  it "держит деньги списанными при неизвестном исходе" do
    stub_request(:post, url).to_raise(Net::ReadTimeout)
    expect(create_payout.value![:record].status).to eq "unknown"
    expect(balance_of(merchant)).to eq 4_950
  end

  it "не создаёт выплату без денег" do
    expect(create_payout(amount: 10_000).failure).to eq [:insufficient_funds]
    expect(Payout.count).to eq 0
    expect(balance_of(merchant)).to eq 10_000
  end

  it "повтор запроса не списывает деньги второй раз" do
    accepted
    2.times { create_payout }
    expect(balance_of(merchant)).to eq 4_950
  end

  it "успех после возврата уходит на разбор, ручное подтверждение снова списывает" do
    accepted
    payout = create_payout.value![:record]
    apply(payout, declined)
    apply(payout, succeeded(5_000))
    expect(payout).to have_attributes(status: "needs_review", error_code: "succeeded_after_failure")
    expect(balance_of(merchant)).to eq 10_000

    expect(Payouts::Resolve.new.call(payout:, status: "succeeded")).to be_success
    expect(balance_of(merchant)).to eq 4_950
  end
end
