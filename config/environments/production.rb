Rails.application.configure do
  config.enable_reloading = false
  config.eager_load = true
  config.consider_all_requests_local = false
  config.assets.compile = false
  config.public_file_server.enabled = true
  # TLS завершается на балансировщике, он обязан проставлять X-Forwarded-Proto.
  config.force_ssl = true
  config.log_tags = [:request_id]
  config.logger = ActiveSupport::TaggedLogging.new(ActiveSupport::Logger.new($stdout))
  config.log_level = ENV.fetch("LOG_LEVEL", "info")
  config.active_record.dump_schema_after_migration = false
  # Терять задачи при рестарте нельзя, поэтому в production только Sidekiq.
  config.active_job.queue_adapter = :sidekiq
end
