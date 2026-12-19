# Ночная сверка: операции провайдеров против наших и балансы против журнала.
# Ничего не исправляет, только пишет отчёт с расхождениями.
class ReconciliationJob < ApplicationJob
  queue_as :low

  def perform(date = nil)
    date = date ? Date.parse(date.to_s) : Date.yesterday
    ProviderAccount.where(active: true).find_each { |account| reconcile_provider(account, date) }
    reconcile_balances(date)
  end

  private

  def reconcile_provider(account, date)
    remote = account.client_gateway.settlements(date).index_by { |item| item[:external_id] }
    local = succeeded_at_provider(account, date).index_by(&:id)

    issues = remote.filter_map { |id, item| remote_issue(account, id, item) }
    issues += (local.keys - remote.keys).filter_map { |id| missing_issue(account, local[id]) }
    report(date, account, (remote.keys | local.keys).size, issues)
  rescue GatewayError, KeyError => e
    report(date, account, 0, [{ issue: "report_unavailable", details: e.message }])
  end

  def succeeded_at_provider(account, date)
    account.payment_attempts.status_succeeded.joins(:payment).where(payments: { paid_at: date.all_day }).to_a +
      account.payouts.status_succeeded.where(paid_at: date.all_day).to_a
  end

  def remote_issue(account, id, item)
    record = account.payment_attempts.find_by(id:) || account.payouts.find_by(id:)
    return { external_id: id, issue: "unknown_to_us", provider_amount: item[:amount] } if record.nil?
    return { external_id: id, issue: "status_mismatch", our_status: record.status } unless record.status_succeeded?
    return if record.amount == item[:amount]

    { external_id: id, issue: "amount_mismatch", provider_amount: item[:amount], our_amount: record.amount }
  end

  # Операция на границе суток могла попасть в соседний отчёт, поэтому переспрашиваем напрямую.
  def missing_issue(account, record)
    return if account.client_gateway.check_status(record).status == :succeeded

    { external_id: record.id, issue: "missing_at_provider", our_amount: record.amount }
  end

  def reconcile_balances(date)
    # Один запрос, то есть один снимок данных: параллельные проводки не дадут ложных расхождений.
    rows = Balance.left_joins(:ledger_entries).group("balances.id", "balances.amount")
                  .pluck("balances.id", "balances.amount", Arel.sql("COALESCE(SUM(ledger_entries.amount), 0)::bigint"))
    issues = rows.filter_map do |id, amount, ledger|
      { balance_id: id, issue: "ledger_mismatch", balance: amount, ledger: } if amount != ledger
    end
    report(date, nil, rows.size, issues)
  end

  def report(date, account, checked_count, discrepancies)
    Rails.logger.error("[reconciliation] #{date} account=#{account&.id} issues=#{discrepancies.size}") if discrepancies.any?
    ReconciliationReport.find_or_initialize_by(date:, provider_account: account)
                        .update!(checked_count:, discrepancies:)
  end
end
