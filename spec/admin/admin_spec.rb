require "rails_helper"

RSpec.describe "Админка" do
  let(:auth) { { "Authorization" => ActionController::HttpAuthentication::Basic.encode_credentials("admin", "admin") } }
  let(:merchant) { create(:merchant) }

  it "закрыта без пароля" do
    get "/admin"
    expect(response).to have_http_status(401)
  end

  it "открывает все разделы" do
    attempt = create(:payment_attempt, payment: create(:payment, merchant:))
    payout = create(:payout, merchant:)
    account = attempt.provider_account
    rule = route(account)
    report = ReconciliationReport.create!(date: Date.current, discrepancies: [{ issue: "x" }])

    ["/admin", "/admin/payments", "/admin/payments/#{attempt.payment_id}", "/admin/payouts", "/admin/payouts/#{payout.id}",
     "/admin/merchants", "/admin/merchants/new", "/admin/merchants/#{merchant.id}", "/admin/merchants/#{merchant.id}/edit",
     "/admin/provider_accounts", "/admin/provider_accounts/#{account.id}", "/admin/provider_accounts/#{account.id}/edit",
     "/admin/routing_rules", "/admin/routing_rules/#{rule.id}/edit", "/admin/reconciliation_reports",
     "/admin/reconciliation_reports/#{report.id}"].each do |path|
      get path, headers: auth
      expect(response).to have_http_status(200), "#{path}: #{response.status}"
    end
  end

  it "вручную закрывает платёж через журнал" do
    payment = create(:payment, merchant:)
    put "/admin/payments/#{payment.id}/resolve?status=succeeded", headers: auth
    expect(payment.reload.status).to eq "succeeded"
    expect(balance_of(merchant)).to eq 9_650
  end

  it "не даёт править баланс через форму мерчанта" do
    balance = merchant.balances.first
    put "/admin/merchants/#{merchant.id}", headers: auth,
        params: { merchant: { balances_attributes: { "0" => { id: balance.id, amount: 999, max_payment_amount: 50 } } } }
    expect(balance.reload).to have_attributes(amount: 0, max_payment_amount: 50)
  end

  it "перевыпускает ключ" do
    old_key = merchant.api_key
    put "/admin/merchants/#{merchant.id}/rotate_key", headers: auth
    expect(Merchant.authenticate(old_key)).to be_nil
    expect(Merchant.authenticate(response.body[/sk_\h+/])).to eq merchant
  end
end
