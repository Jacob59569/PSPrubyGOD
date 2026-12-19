require "rails_helper"

RSpec.describe BrazilPix::Client do
  let(:account) { create(:provider_account) }
  let(:client) { described_class.new(account) }

  it "подписывает запрос" do
    freeze_time do
      body = { amount: 1 }.to_json
      signature = OpenSSL::HMAC.hexdigest("SHA256", "secret", "#{Time.now.to_i}.POST.v1/charges.#{body}")
      request = stub_request(:post, "#{account.base_url}v1/charges")
                .with(body:, headers: { "X-Api-Key" => "key", "X-Signature" => signature })
                .to_return(status: 201, body: "{}")
      client.create_charge(amount: 1)
      expect(request).to have_been_requested
    end
  end

  { 404 => GatewayError::NotFound, 409 => GatewayError::UnknownOutcome, 503 => GatewayError::UnknownOutcome,
    401 => GatewayError::Rejected, 422 => GatewayError::Rejected }.each do |status, error|
    it "HTTP #{status} => #{error}" do
      stub_charge(account, status:, body: "{}")
      expect { client.create_charge({}) }.to raise_error(error)
    end
  end
end

RSpec.describe BrazilPix::Gateway do
  let(:account) { create(:provider_account) }
  let(:attempt) { create(:payment_attempt, provider_account: account) }

  # Иначе смена ключа у провайдера массово "отклонила" бы живые платежи.
  it "ошибка авторизации при опросе не считается отказом" do
    stub_request(:get, "#{account.base_url}v1/charges/#{attempt.id}").to_return(status: 401)
    expect(described_class.new(account).check_status(attempt).status).to eq :unknown
  end

  it "незнакомый статус считается неизвестным исходом" do
    stub_request(:get, "#{account.base_url}v1/charges/#{attempt.id}")
      .to_return(status: 200, body: charge_body(status: "SOMETHING_NEW"))
    expect(described_class.new(account).check_status(attempt).status).to eq :unknown
  end
end
