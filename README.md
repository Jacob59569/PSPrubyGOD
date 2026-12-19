# Payment Platform (PSP)

Платёжный сервис: принимает платежи и отправляет выплаты через внешних провайдеров, ведёт балансы мерчантов.

Стек: Ruby 3.2, Rails 7.2, PostgreSQL, Grape, dry-validation, dry-monads, Sidekiq, ActiveAdmin, RSpec.

> Провайдеры `brazil_pix` и `crypto_usdt` учебные: их API придуман и работает с песочницей `sandbox/providers.ru`.
> Для настоящих платежей нужны договор с провайдером и шлюз по его документации.

## Запуск

Нужны Ruby 3.2 и PostgreSQL. Параметры БД: `PGHOST`, `PGPORT`, `PGUSER` (по умолчанию системный пользователь), `PGPASSWORD`.

```bash
bundle install
bin/rails db:prepare          # создаст БД и напечатает API-ключ демо-мерчанта
bundle exec puma sandbox/providers.ru -p 4001   # в отдельном терминале
bundle exec puma -C config/puma.rb              # http://localhost:3000
```

Без `REDIS_URL` фоновые задачи идут в потоках веб-процесса, а периодический проход запускается вручную: `bin/rails psp:tick`.
С Redis: `REDIS_URL=redis://localhost:6379/0 bundle exec sidekiq -C config/sidekiq.yml`.

Тесты: `bundle exec rspec`. Админка: `/admin`, локально `admin` / `admin`.

## API

Суммы всегда целые, в минорных единицах: `10000` это 100.00 BRL, `12500000` это 12.5 USDT.

```bash
curl -X POST http://localhost:3000/api/v1/payments \
  -H "Authorization: Bearer $API_KEY" -H "Idempotency-Key: order-1" -H "Content-Type: application/json" \
  -d '{"order_id":"1","amount":10000,"currency":"BRL","country":"BR"}'
```

| Метод | Путь | Что делает |
|---|---|---|
| POST | `/api/v1/payments` | создать платёж |
| GET | `/api/v1/payments/:id` | статус платежа |
| POST | `/api/v1/payouts` | создать выплату (`destination`: ключ PIX или адрес TRC20) |
| GET | `/api/v1/payouts/:id` | статус выплаты |
| GET | `/api/v1/balances` | балансы |
| POST | `/api/v1/callbacks/:account_id` | вебхуки провайдеров |

POST требует `Idempotency-Key`: повтор с теми же данными вернёт ту же запись (200), с другими даст 409.

### Вебхуки мерчанту

Заголовок `X-PSP-Signature: t=<время>,v1=<HMAC-SHA256(секрет, "t.тело")>`. Доставка «минимум один раз», повторы отсеиваются по `id`.

## Как устроены деньги

- Баланс меняет только `Ledger::UpdateBalance`: блокировка строки, запись в журнал, уникальный индекс против повторной проводки.
- Каскад идёт к следующему шлюзу только после точного отказа. Таймаут или 5xx означают неизвестный исход: платёж ждёт опроса, чтобы не списать с клиента дважды.
- Выплата списывает деньги при создании. Возврат на баланс только при точном отказе провайдера.
- Расхождения (другая сумма, двойная оплата, успех выплаты после возврата) получают `needs_review` и решаются в админке.
- Сроки опроса и уведомления лежат в PostgreSQL, раз в минуту их подбирает `EnqueueDueWorkJob`.

## Новый провайдер

1. `app/gateways/<имя>/` с `client.rb`, `mapper.rb`, `webhook_parser.rb`, `gateway.rb` (образец: `brazil_pix`).
2. Контракт вебхука в `app/contracts/callbacks/`.
3. Строка в `ProviderAccount::GATEWAYS`.
4. Аккаунт и правило маршрутизации в админке.

## Production

Обязательные переменные: `DATABASE_URL`, `REDIS_URL`, `SECRET_KEY_BASE`, `PUBLIC_BASE_URL`, `ADMIN_USER`, `ADMIN_PASSWORD`,
`ENCRYPTION_PRIMARY_KEY`, `ENCRYPTION_DETERMINISTIC_KEY`, `ENCRYPTION_SALT`.

Перед запуском: `RAILS_ENV=production bin/rails assets:precompile db:migrate`.

Чего пока нет: возвраты (refund) и чарджбэки, ограничение частоты запросов, роли и журнал действий в админке, KYC/AML.
Данные карт сервис не принимает и не хранит: для этого нужен PCI DSS.
