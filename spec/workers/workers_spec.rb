require "rails_helper"

RSpec.describe "Фоновые задачи", type: :model do
  let(:merchant) { create(:merchant, brl: 10_000) }
  let(:account) { create(:provider_account) }
  let(:payment) { create(:payment, merchant:) }
  let(:attempt) { create(:payment_attempt, payment:, provider_account: account, status: "unknown") }

  describe PollPaymentStatusJob do
    def stub_status(record, path: "charges", **response)
      stub_request(:get, "#{account.base_url}v1/#{path}/#{record.id}").to_return(response)
    end

    it "выясняет исход зависшего платежа и не опрашивает раньше срока" do
      request = stub_status(attempt, status: 200, body: charge_body(status: "PAID"))
      described_class.perform_now(attempt)
      expect(request).not_to have_been_requested

      travel(3.minutes) { described_class.perform_now(attempt) }
      expect(payment.reload.status).to eq "succeeded"
    end

    it "верит ответу 'не найдено' только спустя время" do
      stub_status(attempt, status: 404)
      travel(3.minutes) { described_class.perform_now(attempt) }
      expect(payment.reload.status).to eq "pending"
      travel(20.minutes) { described_class.perform_now(attempt) }
      expect(payment.reload).to have_attributes(status: "failed", error_code: "not_found_at_provider")
    end

    it "по выплате 'не найдено' решает человек" do
      payout = create(:payout, merchant:, provider_account: account, status: "unknown")
      stub_status(payout, path: "transfers", status: 404)
      travel(20.minutes) { described_class.perform_now(payout) }
      expect(payout.reload.status).to eq "needs_review"
    end
  end

  describe SendMerchantWebhookJob do
    let(:delivery) { WebhookDelivery.enqueue_for(payment) && WebhookDelivery.last }

    before { allow(SafeHttp).to receive(:resolve).and_return("93.184.216.34") }

    it "подписывает и доставляет" do
      request = stub_request(:post, "https://shop.example/hooks").with do |r|
        timestamp, digest = r.headers["X-Psp-Signature"].match(/t=(\d+),v1=(\h+)/).captures
        digest == OpenSSL::HMAC.hexdigest("SHA256", merchant.webhook_secret, "#{timestamp}.#{r.body}")
      end.to_return(status: 200)
      2.times { described_class.perform_now(delivery) }
      expect(request).to have_been_requested.once
      expect(delivery.reload.status).to eq "delivered"
    end

    it "повторяет с задержкой и сдаётся после лимита" do
      stub_request(:post, "https://shop.example/hooks").to_return(status: 500)
      described_class.perform_now(delivery)
      expect(delivery.reload).to have_attributes(status: "pending", attempts_count: 1, next_attempt_at: be_future)

      delivery.update!(attempts_count: WebhookDelivery::MAX_ATTEMPTS - 1, next_attempt_at: 1.second.ago)
      described_class.perform_now(delivery)
      expect(delivery.reload.status).to eq "failed"
    end
  end

  describe SafeHttp do
    %w[127.0.0.1 10.0.0.5 169.254.169.254 [::1] [::ffff:127.0.0.1] 0.0.0.0].each do |host|
      it "не ходит на #{host}" do
        expect { described_class.post("http://#{host}/", "{}") }.to raise_error(SafeHttp::Error, /private address/)
      end
    end
  end

  describe EnqueueDueWorkJob do
    it "ставит в очередь просроченное и закрывает брошенный каскад" do
      attempt
      stuck = create(:payment, merchant:, status: "processing", created_at: 1.hour.ago)
      travel 3.minutes
      expect { described_class.perform_now }.to have_enqueued_job(PollPaymentStatusJob).with(attempt)
      expect(stuck.reload).to have_attributes(status: "failed", error_code: "interrupted")
    end
  end

  describe ReconciliationJob do
    it "находит расхождения с провайдером и с журналом" do
      paid = create(:payment, merchant:, status: "succeeded", paid_at: Time.utc(2026, 1, 1, 12))
      ours = create(:payment_attempt, payment: paid, provider_account: account, status: "succeeded")
      stub_request(:get, "#{account.base_url}v1/settlements/2026-01-01").to_return(
        status: 200, body: { items: [{ external_id: ours.id, amount: 1 }, { external_id: "ghost", amount: 5 }] }.to_json
      )
      described_class.perform_now("2026-01-01")

      provider_report = ReconciliationReport.find_by!(provider_account: account)
      expect(provider_report.discrepancies.pluck("issue")).to contain_exactly("amount_mismatch", "unknown_to_us")
      # Фабрика кладёт начальный остаток мимо журнала, сверка обязана это заметить.
      expect(ReconciliationReport.find_by!(provider_account: nil).discrepancies.pluck("issue")).to eq ["ledger_mismatch"]
    end
  end
end
