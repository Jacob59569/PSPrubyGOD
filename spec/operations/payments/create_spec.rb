require "rails_helper"

RSpec.describe Payments::Create do
  let(:merchant) { create(:merchant) }
  let(:primary) { create(:provider_account) }
  let(:backup) { create(:provider_account) }
  let(:params) { { order_id: "o-1", amount: 10_000, currency: "BRL", country: "BR" } }

  before do
    route(primary, priority: 1)
    route(backup, priority: 2)
  end

  def call(key: "k1", **overrides)
    described_class.new.call(merchant:, params: params.merge(overrides), idempotency_key: key)
  end

  def payment_from(result) = result.value![:record]

  it "отправляет платёж в приоритетный шлюз" do
    stub_charge(primary, status: 201, body: charge_body)
    payment = payment_from(call)

    expect(payment).to have_attributes(status: "pending", fee_amount: 350, payment_data: { "qr_code" => "QR" })
    expect(payment.attempts.sole).to have_attributes(provider_account: primary, provider_reference: "ch_1", status: "pending")
    expect(balance_of(merchant)).to eq 0
  end

  it "переходит к следующему шлюзу после отказа" do
    stub_charge(primary, status: 422, body: { error: { code: "LIMIT_EXCEEDED" } }.to_json)
    stub_charge(backup, status: 201, body: charge_body)
    payment = payment_from(call)

    expect(payment.status).to eq "pending"
    expect(payment.attempts.order(:created_at).pluck(:status, :error_code))
      .to eq [["declined", "provider_limit_exceeded"], ["pending", nil]]
  end

  it "переходит к следующему шлюзу, если соединение не установлено" do
    stub_request(:post, "#{primary.base_url}v1/charges").to_raise(Errno::ECONNREFUSED)
    stub_charge(backup, status: 201, body: charge_body)
    expect(payment_from(call).status).to eq "pending"
  end

  it "не каскадирует отказ антифрода" do
    stub_charge(primary, status: 422, body: { error: { code: "FRAUD_SUSPECTED" } }.to_json)
    second = stub_charge(backup, status: 201, body: charge_body)

    expect(payment_from(call)).to have_attributes(status: "failed", error_code: "fraud_suspected")
    expect(second).not_to have_been_requested
  end

  [["таймаут чтения", ->(stub) { stub.to_raise(Net::ReadTimeout) }],
   ["обрыв соединения", ->(stub) { stub.to_raise(Errno::ECONNRESET) }],
   ["ответ 500", ->(stub) { stub.to_return(status: 500) }],
   ["нечитаемый ответ 200", ->(stub) { stub.to_return(status: 200, body: "<html>") }],
   ["ответ без обязательных полей", ->(stub) { stub.to_return(status: 200, body: "{}") }]].each do |name, behaviour|
    it "не каскадирует при неизвестном исходе: #{name}" do
      behaviour.call(stub_request(:post, "#{primary.base_url}v1/charges"))
      second = stub_charge(backup, status: 201, body: charge_body)
      payment = payment_from(call)

      expect(payment.status).to eq "pending"
      expect(payment.attempts.sole.status).to eq "unknown"
      expect(second).not_to have_been_requested
    end
  end

  it "завершается отказом, когда отказали все" do
    [primary, backup].each { |a| stub_charge(a, status: 422, body: { error: { code: "LIMIT_EXCEEDED" } }.to_json) }
    expect(payment_from(call)).to have_attributes(status: "failed", error_code: "provider_limit_exceeded")
    expect(WebhookDelivery.sole.event_type).to eq "payment.failed"
  end

  it "выбирает маршрут по стране" do
    RoutingRule.find_by!(provider_account: primary).update!(country: "AR")
    stub_charge(backup, status: 201, body: charge_body)
    expect(payment_from(call).attempts.sole.provider_account).to eq backup
  end

  it "не создаёт второй платёж по тому же ключу" do
    charge = stub_charge(primary, status: 201, body: charge_body)
    first = payment_from(call)
    second = call

    expect(second.value!).to eq(record: first, replayed: true)
    expect(charge).to have_been_requested.once
  end

  it "отклоняет тот же ключ с другими параметрами" do
    stub_charge(primary, status: 201, body: charge_body)
    call
    expect(call(amount: 1).failure).to eq [:idempotency_conflict]
  end

  it "соблюдает лимит мерчанта и набор подключённых валют" do
    merchant.balances.first.update!(max_payment_amount: 9_999)
    expect(call.failure).to eq [:amount_limit_exceeded]
    expect(call(currency: "USDT").failure).to eq [:currency_not_enabled]
    expect(Payment.count).to eq 0
  end
end
