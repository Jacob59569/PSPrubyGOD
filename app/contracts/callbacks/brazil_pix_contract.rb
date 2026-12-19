module Callbacks
  class BrazilPixContract < ApplicationContract
    json do
      required(:type).filled(:string, included_in?: %w[charge transfer])
      required(:data).hash do
        required(:id).filled(:string)
        required(:external_id).filled(:string)
        required(:status).filled(:string)
        required(:amount).filled(:integer)
        required(:currency).filled(:string)
        optional(:error_code).maybe(:string)
      end
    end
  end
end
