module Payouts
  # Ручное решение поддержки по выплате.
  class Resolve < ApplicationOperation
    def call(payout:, status:)
      payout.with_lock do
        next Failure(:not_resolvable) unless payout.open? || payout.status_needs_review?

        case status.to_s
        when "succeeded" then succeed(payout)
        when "failed"
          Refund.new.call(payout, error_code: "manually_failed")
          Success(payout)
        else Failure(:invalid_status)
        end
      end
    end

    private

    def succeed(payout)
      # Если деньги уже возвращали мерчанту, списываем их снова.
      unless payout.funds_debited?
        debit = Ledger::UpdateBalance.new.call(
          balance: payout.balance, reference: payout,
          entries: { payout_redebit: -payout.amount, payout_fee_redebit: -payout.fee_amount }
        )
        return debit if debit.failure?
      end
      payout.update!(status: :succeeded, error_code: nil, paid_at: Time.current)
      WebhookDelivery.enqueue_for(payout)
      Success(payout)
    end
  end
end
