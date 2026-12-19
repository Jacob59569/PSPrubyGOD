require "rails_helper"

RSpec.describe Payments::ApplyStatus do
  let(:merchant) { create(:merchant) }
  let(:payment) { create(:payment, merchant:) }
  let(:attempt) { create(:payment_attempt, payment:) }

  def apply(response, to: attempt, source: :callback)
    Payments::ApplyStatus.new.call(attempt: to, response:, source:)
    payment.reload
  end

  it "зачисляет сумму за вычетом комиссии и уведомляет мерчанта один раз" do
    2.times { apply(succeeded(10_000)) }
    expect(payment).to have_attributes(status: "succeeded", paid_at: be_present)
    expect(balance_of(merchant)).to eq 9_650
    expect(WebhookDelivery.sole.event_type).to eq "payment.succeeded"
  end

  it "зачисляет деньги, даже если очередь задач недоступна" do
    allow(SendMerchantWebhookJob).to receive(:perform_later).and_raise(RedisClient::CannotConnectError)
    apply(succeeded(10_000))
    expect(balance_of(merchant)).to eq 9_650
    expect(WebhookDelivery.due.count).to eq 1
  end

  it "отправляет на разбор при расхождении суммы или валюты" do
    apply(succeeded(9_999))
    expect(payment).to have_attributes(status: "needs_review", error_code: "amount_mismatch")
    expect(balance_of(merchant)).to eq 0
  end

  it "не отменяет успех поздним отказом" do
    apply(succeeded(10_000))
    apply(declined)
    expect(payment.status).to eq "succeeded"
  end

  it "засчитывает успех, пришедший после отказа" do
    apply(declined)
    expect(payment.status).to eq "failed"
    apply(succeeded(10_000))
    expect(payment.status).to eq "succeeded"
    expect(balance_of(merchant)).to eq 9_650
  end

  it "не зачисляет вторую оплату через другую попытку" do
    apply(succeeded(10_000))
    other = create(:payment_attempt, payment:)
    apply(succeeded(10_000), to: other)
    expect(other.reload).to have_attributes(status: "needs_review", error_code: "duplicate_payment")
    expect(balance_of(merchant)).to eq 9_650
  end

  context "когда каскад ещё идёт" do
    let(:payment) { create(:payment, merchant:, status: "processing") }

    it "отказ вебхуком не закрывает платёж" do
      apply(declined)
      expect(attempt.reload.status).to eq "declined"
      expect(payment.status).to eq "processing"
    end

    it "ответ pending после успешного вебхука не откатывает статус" do
      apply(succeeded(10_000))
      apply(response_with(:pending, provider_reference: "ref-1"), source: :cascade)
      expect(payment.status).to eq "succeeded"
    end
  end

  describe Payments::Resolve do
    it "вручную зачисляет спорный платёж через журнал" do
      apply(succeeded(9_999))
      expect(described_class.new.call(payment:, status: "succeeded")).to be_success
      expect(balance_of(merchant)).to eq 9_650
      apply(succeeded(10_000))
      expect(balance_of(merchant)).to eq 9_650
    end

    it "не меняет завершённый платёж" do
      apply(succeeded(10_000))
      expect(described_class.new.call(payment:, status: "failed").failure).to eq :not_resolvable
    end
  end
end
