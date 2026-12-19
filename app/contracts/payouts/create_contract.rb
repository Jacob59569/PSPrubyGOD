module Payouts
  class CreateContract < ApplicationContract
    TRON_ADDRESS = /\AT[1-9A-HJ-NP-Za-km-z]{33}\z/

    json do
      required(:order_id).filled(:string, max_size?: 100)
      required(:amount).filled(:integer, gt?: 0, lteq?: MAX_AMOUNT)
      required(:currency).filled(:string, included_in?: Currency::CODES)
      required(:destination).filled(:string, max_size?: 140)
      optional(:country).filled(:string, format?: /\A[A-Z]{2}\z/)
      optional(:notification_url).filled(:string, max_size?: 2000)
    end

    rule(:notification_url).validate(:webhook_url)

    rule(:destination, :currency) do
      if values[:currency] == "USDT" && !values[:destination].match?(TRON_ADDRESS)
        key(:destination).failure("must be a TRC20 address")
      end
    end
  end
end
