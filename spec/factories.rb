FactoryBot.define do
  factory :merchant do
    name { "Shop" }
    payment_fee_bps { 350 }
    payout_fee_bps { 100 }
    webhook_url { "https://shop.example/hooks" }

    transient { brl { 0 } }

    # Начальный остаток без журнала: для тестов, где важны только последующие движения.
    after(:create) { |merchant, evaluator| merchant.balances.create!(currency: "BRL", amount: evaluator.brl) }
  end

  factory :provider_account do
    sequence(:name) { |n| "pix-#{n}" }
    sequence(:base_url) { |n| "https://pix#{n}.example/" }
    gateway { "brazil_pix" }
    currency { "BRL" }
    api_key { "key" }
    api_secret { "secret" }

    trait :usdt do
      gateway { "crypto_usdt" }
      currency { "USDT" }
    end
  end

  factory :routing_rule do
    provider_account
    direction { "payment" }
  end

  factory :payment do
    merchant
    sequence(:idempotency_key) { |n| "pay-#{n}" }
    request_fingerprint { "f" }
    order_id { "order-1" }
    amount { 10_000 }
    fee_amount { 350 }
    currency { "BRL" }
    status { "pending" }
  end

  factory :payment_attempt do
    payment
    provider_account
    status { "pending" }
  end

  factory :payout do
    merchant
    provider_account
    sequence(:idempotency_key) { |n| "out-#{n}" }
    request_fingerprint { "f" }
    order_id { "payout-1" }
    amount { 5_000 }
    fee_amount { 50 }
    currency { "BRL" }
    destination { "user@example.com" }
    status { "pending" }
  end
end
