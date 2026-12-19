# Спрашивает у провайдера статус зависшей попытки платежа или выплаты.
class PollPaymentStatusJob < ApplicationJob
  queue_as :critical

  # Сколько ждать, прежде чем поверить ответу "не найдено".
  NOT_FOUND_GRACE = 15.minutes

  def perform(record)
    return unless record.claim_poll

    response = record.provider_account.client_gateway.check_status(record)
    return if response.status == :not_found && record.created_at > NOT_FOUND_GRACE.ago

    if record.is_a?(Payout)
      Payouts::ApplyStatus.new.call(payout: record, response:)
    else
      response = GatewayResponse.new(status: :declined, error_code: "not_found_at_provider") if response.status == :not_found
      Payments::ApplyStatus.new.call(attempt: record, response:, source: :poll)
    end
  end
end
