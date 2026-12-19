module Payments
  # Зачисляет успешный платёж мерчанту. Вызывать под блокировкой платежа.
  class Settle
    def call(payment)
      payment.update!(status: :succeeded, error_code: nil, paid_at: Time.current)
      Ledger::UpdateBalance.new.call(
        balance: payment.balance, reference: payment,
        entries: { payment: payment.amount, payment_fee: -payment.fee_amount }
      ).value!
      WebhookDelivery.enqueue_for(payment)
    end
  end
end
