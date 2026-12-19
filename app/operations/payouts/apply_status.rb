module Payouts
  # Применяет ответ провайдера к выплате. Порядок блокировок: payout -> balance.
  class ApplyStatus
    def call(payout:, response:)
      payout.with_lock do
        payout.update!(provider_reference: response.provider_reference) if response.provider_reference

        case response.status
        when :succeeded then succeed(payout, response)
        when :declined then decline(payout, response.error_code)
        when :pending, :unknown then wait(payout, response)
        # Возвращать деньги по одному только "не найдено" рискованно, решает человек.
        when :not_found then review(payout, "not_found_at_provider") if payout.open?
        end
      end
      payout
    end

    private

    def succeed(payout, response)
      return if payout.status_succeeded? || payout.status_needs_review?
      return review(payout, "amount_mismatch") unless response.amount == payout.amount && response.currency == payout.currency
      # Деньги мерчанту уже вернули, а провайдер всё же выплатил.
      return review(payout, "succeeded_after_failure") if payout.status_failed?

      payout.update!(status: :succeeded, error_code: nil, paid_at: Time.current)
      WebhookDelivery.enqueue_for(payout)
    end

    def decline(payout, error_code)
      return if payout.status_failed? || payout.status_needs_review?
      return review(payout, "declined_after_success") if payout.status_succeeded?

      Refund.new.call(payout, error_code:)
    end

    def wait(payout, response)
      return unless payout.open?
      return if response.status == :unknown && payout.status_pending?

      payout.update!(status: response.status, error_code: response.error_code)
    end

    def review(payout, error_code)
      payout.update!(status: :needs_review, error_code:)
      WebhookDelivery.enqueue_for(payout)
    end
  end
end
