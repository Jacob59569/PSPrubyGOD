require_relative "boot"

require "rails"
require "active_model/railtie"
require "active_job/railtie"
require "active_record/railtie"
require "action_controller/railtie"
require "action_view/railtie"
require "sprockets/railtie"

Bundler.require(*Rails.groups)

module PaymentPlatform
  class Application < Rails::Application
    config.load_defaults 7.2
    config.time_zone = "UTC"
    config.generators.system_tests = nil

    # Sidekiq используется, когда задан REDIS_URL. Без Redis (локально) задачи идут в потоках процесса.
    config.active_job.queue_adapter = ENV["REDIS_URL"].present? ? :sidekiq : :async

    # Адрес, на который провайдеры присылают вебхуки.
    config.x.public_base_url = ENV.fetch("PUBLIC_BASE_URL", "http://localhost:3000")

    # Разрешать ли вебхуки мерчантам на http и приватные адреса. Только для локальной разработки.
    config.x.allow_private_webhooks = false

    # Ключи шифрования секретов в БД. В production обязаны прийти из окружения.
    dev_key = ->(name) { Rails.env.production? ? ENV.fetch(name) : ENV.fetch(name, "local-only-#{name.downcase}-0000000000") }
    config.active_record.encryption.primary_key = dev_key.call("ENCRYPTION_PRIMARY_KEY")
    config.active_record.encryption.deterministic_key = dev_key.call("ENCRYPTION_DETERMINISTIC_KEY")
    config.active_record.encryption.key_derivation_salt = dev_key.call("ENCRYPTION_SALT")
  end
end
