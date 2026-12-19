require "rails_helper"

RSpec.describe "API v1" do
  let(:merchant) { create(:merchant, brl: 10_000) }
  let(:account) { create(:provider_account) }
  let(:headers) do
    { "Authorization" => "Bearer #{merchant.api_key}", "Idempotency-Key" => "k1", "Content-Type" => "application/json" }
  end
  let(:body) { { order_id: "o-1", amount: 10_000, currency: "BRL" } }

  def json = JSON.parse(response.body)
  def post_payment(params = body, with: headers) = post("/api/v1/payments", params: params.to_json, headers: with)

  it "создаёт платёж, повтор отдаёт тот же с кодом 200" do
    route(account)
    stub_charge(account, status: 201, body: charge_body)
    post_payment
    expect(response).to have_http_status(201)
    expect(json).to include("status" => "pending", "amount" => 10_000, "payment_data" => { "qr_code" => "QR" })

    id = json["id"]
    post_payment
    expect(response).to have_http_status(200)
    expect(json["id"]).to eq id
  end

  it "требует ключ API" do
    post_payment(with: headers.merge("Authorization" => "Bearer nope"))
    expect(response).to have_http_status(401)
  end

  it "не пускает отключённого мерчанта" do
    merchant.update!(active: false)
    post_payment
    expect(response).to have_http_status(403)
  end

  it "требует Idempotency-Key" do
    post_payment(with: headers.except("Idempotency-Key"))
    expect(response).to have_http_status(400)
    expect(json.dig("error", "code")).to eq "idempotency_key_required"
  end

  it "возвращает ошибки валидации по полям" do
    post_payment({ amount: -5, currency: "XXX" })
    expect(response).to have_http_status(422)
    expect(json.dig("error", "details").keys).to contain_exactly("order_id", "amount", "currency")

    post_payment(body.merge(notification_url: "http://insecure.example", amount: "10000"))
    expect(json.dig("error", "details").keys).to include("amount")
  end

  it "не принимает небезопасный notification_url" do
    post_payment(body.merge(notification_url: "http://insecure.example"))
    expect(json.dig("error", "details").keys).to eq ["notification_url"]
  end

  it "отвечает 400 на битый JSON" do
    post "/api/v1/payments", params: "{oops", headers: headers
    expect(response).to have_http_status(400)
  end

  it "не показывает чужой платёж" do
    foreign = create(:payment)
    get("/api/v1/payments/#{foreign.id}", headers:)
    expect(response).to have_http_status(404)
  end

  it "создаёт выплату и показывает баланс" do
    route(account, direction: "payout")
    stub_request(:post, "#{account.base_url}v1/transfers").to_return(status: 500)
    post "/api/v1/payouts", params: { order_id: "o", amount: 5_000, currency: "BRL", destination: "pix" }.to_json, headers: headers
    expect(response).to have_http_status(201)
    expect(json["status"]).to eq "pending"

    get("/api/v1/balances", headers:)
    expect(json).to eq("balances" => [{ "currency" => "BRL", "amount" => 4_950 }])
  end

  describe "вебхук провайдера" do
    let(:payment) { create(:payment, merchant:) }
    let(:attempt) { create(:payment_attempt, payment:, provider_account: account) }
    let(:callback) { { type: "charge", data: JSON.parse(charge_body(status: "PAID", external_id: attempt.id)) }.to_json }

    def deliver(to: account, signed_with: to, **options)
      post "/api/v1/callbacks/#{to.id}", params: callback, headers: pix_webhook_headers(signed_with, callback, **options)
    end

    it "зачисляет платёж" do
      deliver
      expect(response).to have_http_status(200)
      expect(payment.reload.status).to eq "succeeded"
      expect(balance_of(merchant)).to eq 19_650
    end

    it "отклоняет чужую подпись и старую отметку времени" do
      deliver(signed_with: create(:provider_account, api_secret: "other"))
      expect(response).to have_http_status(401)
      deliver(timestamp: 10.minutes.ago.to_i)
      expect(response).to have_http_status(401)
      expect(payment.reload.status).to eq "pending"
    end

    it "другой провайдер не может подтвердить этот платёж" do
      deliver(to: create(:provider_account, api_secret: "other"))
      expect(response).to have_http_status(404)
      expect(payment.reload.status).to eq "pending"
    end
  end
end
