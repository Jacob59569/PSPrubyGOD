module API
  module V1
    class Payouts < Grape::API
      before { authenticate_merchant! }

      resource :payouts do
        desc "Создать выплату"
        post { create_with(::Payouts::Create.new, Entities::PayoutEntity) }

        desc "Статус выплаты"
        get(":id") { present current_merchant.payouts.find(params[:id]), with: Entities::PayoutEntity }
      end
    end
  end
end
