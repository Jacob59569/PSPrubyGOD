module Payments
  class CreateContract < ApplicationContract
    json do
      required(:order_id).filled(:string, max_size?: 100)
      required(:amount).filled(:integer, gt?: 0, lteq?: MAX_AMOUNT)
      required(:currency).filled(:string, included_in?: Currency::CODES)
      optional(:country).filled(:string, format?: /\A[A-Z]{2}\z/)
      optional(:customer_email).filled(:string, max_size?: 255, format?: URI::MailTo::EMAIL_REGEXP)
      optional(:return_url).filled(:string, max_size?: 2000)
      optional(:notification_url).filled(:string, max_size?: 2000)
    end

    rule(:return_url).validate(:webhook_url)
    rule(:notification_url).validate(:webhook_url)
  end
end
