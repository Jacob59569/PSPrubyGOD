ActiveAdmin.register_page "Dashboard" do
  menu priority: 1, label: "Обзор"

  content title: "Обзор" do
    panel "Требуют внимания" do
      ul do
        li link_to("Платежи на разборе: #{Payment.status_needs_review.count}", admin_payments_path(q: { status_eq: "needs_review" }))
        li link_to("Выплаты на разборе: #{Payout.status_needs_review.count}", admin_payouts_path(q: { status_eq: "needs_review" }))
        li "Спорные попытки (двойная оплата, расхождение): #{PaymentAttempt.status_needs_review.count}"
        li "Недоставленные вебхуки: #{WebhookDelivery.status_failed.count}"
      end
    end
  end
end
