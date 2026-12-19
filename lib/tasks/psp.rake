namespace :psp do
  desc "Один проход планировщика без Sidekiq: опрос статусов и отправка вебхуков"
  task tick: :environment do
    ActiveJob::Base.queue_adapter = :inline
    EnqueueDueWorkJob.perform_now
  end

  desc "Сверка за дату: rake psp:reconcile[2026-12-19]"
  task :reconcile, [:date] => :environment do |_, args|
    ReconciliationJob.perform_now(args[:date])
    ReconciliationReport.order(updated_at: :desc).limit(ProviderAccount.where(active: true).count + 1).each do |report|
      puts "#{report.date} #{report.provider_account&.name || 'ledger'}: checked=#{report.checked_count} issues=#{report.discrepancies.to_json}"
    end
  end
end
