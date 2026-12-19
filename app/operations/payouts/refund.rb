module Payouts
  # Помечает выплату неуспешной и возвращает сумму с комиссией на баланс. Вызывать под блокировкой выплаты.
  class Refund
    def call(payout, error_code:)
      if payout.funds_debited?
        Ledger::UpdateBalance.new.call(
          balance: payout.balance, reference: payout,
          entries: { payout_reversal: payout.amount, payout_fee_reversal: payout.fee_amount }
        ).value!
      end
      payout.update!(status: :failed, error_code:)
      WebhookDelivery.enqueue_for(payout)
    end
  end
end
