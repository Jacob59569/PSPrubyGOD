module Callbacks
  class CryptoUsdtContract < ApplicationContract
    json do
      required(:object).filled(:string, included_in?: %w[invoice withdrawal])
      required(:uid).filled(:string)
      required(:order_id).filled(:string)
      required(:state).filled(:string)
      required(:asset).filled(:string)
      optional(:received_amount).maybe(:string)
      optional(:reason).maybe(:string)
    end
  end
end
