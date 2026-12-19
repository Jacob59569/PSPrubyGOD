# Демо-данные для локальной разработки: мерчант, три аккаунта песочницы и маршруты.
# db:prepare запускает seeds при создании любой БД, поэтому в test и production выходим.
return unless Rails.env.development?

sandbox = ENV.fetch("SANDBOX_URL", "http://localhost:4001")

accounts = {
  "pix-a" => { gateway: "brazil_pix", currency: "BRL" },
  "pix-b" => { gateway: "brazil_pix", currency: "BRL" },
  "usdt" => { gateway: "crypto_usdt", currency: "USDT" }
}.map do |name, attributes|
  ProviderAccount.find_or_create_by!(name:) do |account|
    # Завершающий слэш нужен: пути клиентов относительные.
    account.assign_attributes(**attributes, base_url: "#{sandbox}/#{name}/", api_key: "sandbox-key-#{name}",
                                            api_secret: "sandbox-secret-#{name}")
  end
end

accounts.each_with_index do |account, index|
  %w[payment payout].each do |direction|
    RoutingRule.find_or_create_by!(provider_account: account, direction:) { |rule| rule.priority = (index + 1) * 10 }
  end
end

if Merchant.exists?(name: "Demo Shop")
  puts "Demo Shop уже есть. Новый ключ можно выпустить в админке."
else
  merchant = Merchant.create!(name: "Demo Shop", payment_fee_bps: 350, payout_fee_bps: 100,
                              webhook_url: "#{sandbox}/merchant")
  Currency::CODES.each { |currency| merchant.balances.create!(currency:) }
  puts "API-ключ Demo Shop (показывается один раз): #{merchant.api_key}"
end
