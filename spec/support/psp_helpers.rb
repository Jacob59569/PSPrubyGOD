module PspHelpers
  def response_with(status, **attributes) = GatewayResponse.new(status:, **attributes)

  def succeeded(amount, currency = "BRL")
    response_with(:succeeded, provider_reference: "ref-1", amount:, currency:)
  end

  def declined(code = "provider_declined") = response_with(:declined, error_code: code)

  def balance_of(merchant, currency = "BRL") = merchant.balances.find_by!(currency:).amount

  def route(account, direction: "payment", priority: 10, country: nil)
    create(:routing_rule, provider_account: account, direction:, priority:, country:)
  end

  def charge_body(status: "WAITING_PAYMENT", amount: 10_000, **extra)
    { id: "ch_1", external_id: "x", status:, amount:, currency: "BRL", qr_code: "QR" }.merge(extra).to_json
  end

  def stub_charge(account, **response)
    stub_request(:post, "#{account.base_url}v1/charges").to_return(response)
  end

  def pix_webhook_headers(account, body, timestamp: Time.now.to_i)
    { "X-Timestamp" => timestamp.to_s, "Content-Type" => "application/json",
      "X-Signature" => OpenSSL::HMAC.hexdigest("SHA256", account.api_secret, "#{timestamp}.#{body}") }
  end
end
