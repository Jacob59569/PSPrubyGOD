source "https://rubygems.org"

ruby "~> 3.2.0"

gem "rails", "~> 7.2.0"
gem "pg", "~> 1.5"
gem "puma", "~> 6.4"
gem "bootsnap", require: false
# json 3 убрал опцию quirks_mode, которую ещё передаёт ActiveSupport 7.2.
gem "json", "< 3"

# API и бизнес-логика
gem "grape", "~> 2.2"
gem "grape-entity", "~> 1.0"
gem "dry-validation", "~> 1.10"
gem "dry-monads", "~> 1.6"
gem "faraday", "~> 2.9"

# Фоновые задачи
gem "sidekiq", "~> 7.3"
gem "sidekiq-cron", "~> 2.0"

# Админка
gem "activeadmin", "~> 3.2"
gem "sassc-rails", "~> 2.1"
gem "sprockets-rails", "~> 3.5"

group :development, :test do
  gem "rspec-rails", "~> 7.0"
  gem "factory_bot_rails", "~> 6.4"
end

group :test do
  gem "webmock", "~> 3.23"
end
