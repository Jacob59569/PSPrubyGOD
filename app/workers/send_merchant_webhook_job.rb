# Доставка "минимум один раз": мерчант должен отсеивать повторы по id события.
class SendMerchantWebhookJob < ApplicationJob
  queue_as :webhooks

  def perform(delivery)
    return unless delivery.claim

    body = { id: delivery.id, type: delivery.event_type, created_at: delivery.created_at.iso8601,
             data: delivery.payload }.to_json
    code = SafeHttp.post(delivery.url, body, "X-PSP-Signature" => delivery.signature(body, Time.now.to_i))

    (200..299).cover?(code) ? delivery.mark_delivered!(code) : delivery.mark_attempt_failed!("HTTP #{code}", code:)
  rescue SafeHttp::Error => e
    delivery.mark_attempt_failed!(e.message)
  end
end
