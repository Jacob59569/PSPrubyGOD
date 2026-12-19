# Песочница провайдеров для локальной разработки. Всё хранится в памяти.
#
#   bundle exec puma sandbox/providers.ru -p 4001
#
# Последние две цифры суммы в минорных единицах задают сценарий:
#   01 - шлюз pix-a отказывает по лимиту (каскад уйдёт на pix-b)
#   02 - отказ антифрода (каскада нет)
#   03 - операция создана, но ответ 500 (исход неизвестен, выяснит опрос)
#   04 - зависает в обработке навсегда
#   05 - провайдер сообщает об отказе вебхуком
#   иначе - успех вебхуком через секунду
require "json"
require "net/http"
require "openssl"
require "securerandom"
require "time"

class PixSandbox
  def initialize(name, secret)
    @name = name
    @secret = secret
    @items = {}
  end

  def call(env)
    request = Rack::Request.new(env)
    path = request.path_info.delete_prefix("/")
    body = request.body ? request.body.read : ""
    return reply(401, error: { code: "UNAUTHORIZED" }) unless signed?(env, request.request_method, path, body)

    case [request.request_method, path]
    in ["POST", "v1/charges"] then create("charge", JSON.parse(body))
    in ["POST", "v1/transfers"] then create("transfer", JSON.parse(body))
    in ["GET", %r{\Av1/(?:charges|transfers)/(.+)\z}]
      item = @items[path.split("/").last]
      item ? reply(200, public(item)) : reply(404, error: { code: "NOT_FOUND" })
    in ["GET", %r{\Av1/settlements/(.+)\z}]
      date = path.split("/").last
      items = @items.values.select { |i| i["status"] == "PAID" && i["paid_on"] == date }
      reply(200, items: items.map { |i| i.slice("external_id", "amount") })
    else reply(404, error: { code: "NOT_FOUND" })
    end
  end

  private

  def signed?(env, method, path, body)
    expected = OpenSSL::HMAC.hexdigest("SHA256", @secret, [env["HTTP_X_TIMESTAMP"], method, path, body].join("."))
    expected == env["HTTP_X_SIGNATURE"]
  end

  def create(type, params)
    scenario = params["amount"] % 100
    return reply(422, error: { code: "LIMIT_EXCEEDED" }) if scenario == 1 && @name == "pix-a"
    return reply(422, error: { code: "FRAUD_SUSPECTED" }) if scenario == 2

    item = { "id" => "#{@name}-#{SecureRandom.hex(6)}", "type" => type, "external_id" => params["external_id"],
             "amount" => params["amount"], "currency" => params["currency"],
             "status" => type == "charge" ? "WAITING_PAYMENT" : "PROCESSING", "callback_url" => params["callback_url"] }
    item["qr_code"] = "00020126SANDBOX#{item['id']}" if type == "charge"
    @items[item["external_id"]] = item
    initial = public(item)
    finish_later(item, scenario)
    scenario == 3 ? [500, {}, ["oops"]] : reply(201, initial)
  end

  def finish_later(item, scenario)
    return if scenario == 4

    Thread.new do
      sleep 1
      item["status"] = scenario == 5 ? "REJECTED" : "PAID"
      item["error_code"] = "BANK_UNAVAILABLE" if scenario == 5
      item["paid_on"] = Time.now.utc.to_date.iso8601 if scenario != 5
      notify(item) unless scenario == 3
    end
  end

  def notify(item)
    body = { type: item["type"], data: public(item) }.to_json
    timestamp = Time.now.to_i.to_s
    Net::HTTP.post(URI(item["callback_url"]), body, "Content-Type" => "application/json", "X-Timestamp" => timestamp,
                   "X-Signature" => OpenSSL::HMAC.hexdigest("SHA256", @secret, "#{timestamp}.#{body}"))
  rescue StandardError => e
    warn "[#{@name}] callback failed: #{e.message}"
  end

  def public(item) = item.except("callback_url", "paid_on", "type")
  def reply(status, body) = [status, { "content-type" => "application/json" }, [body.to_json]]
end

class UsdtSandbox
  def initialize(secret)
    @secret = secret
    @items = {}
  end

  def call(env)
    request = Rack::Request.new(env)
    path = request.path_info.delete_prefix("/")
    body = request.body ? request.body.read : ""
    expected = OpenSSL::HMAC.hexdigest("SHA512", @secret, path + body)
    return reply(401, reason: "unauthorized") unless expected == env["HTTP_AUTHORIZATION_SIGNATURE"]

    if request.post?
      create(path == "invoices" ? "invoice" : "withdrawal", JSON.parse(body))
    elsif path.start_with?("settlements/")
      items = @items.values.select { |i| i["state"] == "completed" && i["paid_on"] == path.split("/").last }
      reply(200, items: items.map { |i| { order_id: i["order_id"], amount: i["amount"] } })
    else
      item = @items[path.split("/").last]
      item ? reply(200, public(item)) : reply(404, reason: "not_found")
    end
  end

  private

  def create(object, params)
    item = { "object" => object, "uid" => "usdt-#{SecureRandom.hex(6)}", "order_id" => params["order_id"],
             "asset" => "USDT", "amount" => params["amount"], "state" => "new", "received_amount" => nil,
             "callback_url" => params["callback_url"], "network" => params["network"],
             "address" => params["address"] || "TSandboxAddress#{SecureRandom.hex(4)}" }
    @items[item["order_id"]] = item
    initial = public(item)
    Thread.new do
      sleep 1
      item.merge!("state" => "completed", "received_amount" => item["amount"], "paid_on" => Time.now.utc.to_date.iso8601)
      body = public(item).to_json
      Net::HTTP.post(URI(item["callback_url"]), body, "Content-Type" => "application/json",
                     "X-Webhook-Signature" => OpenSSL::HMAC.hexdigest("SHA512", @secret, body))
    rescue StandardError => e
      warn "[usdt] callback failed: #{e.message}"
    end
    reply(201, initial)
  end

  def public(item) = item.except("callback_url", "paid_on")
  def reply(status, body) = [status, { "content-type" => "application/json" }, [body.to_json]]
end

# Приёмник уведомлений мерчанту: печатает их в консоль.
merchant = lambda do |env|
  warn "[merchant webhook] #{env['HTTP_X_PSP_SIGNATURE']} #{Rack::Request.new(env).body.read}"
  [200, {}, ["ok"]]
end

map("/pix-a") { run PixSandbox.new("pix-a", "sandbox-secret-pix-a") }
map("/pix-b") { run PixSandbox.new("pix-b", "sandbox-secret-pix-b") }
map("/usdt") { run UsdtSandbox.new("sandbox-secret-usdt") }
map("/merchant") { run merchant }
