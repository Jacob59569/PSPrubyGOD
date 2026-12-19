module API
  module V1
    class Payments < Grape::API
      before { authenticate_merchant! }

      resource :payments do
        desc "Создать платёж"
        post { create_with(::Payments::Create.new, Entities::PaymentEntity) }

        desc "Статус платежа"
        get(":id") { present current_merchant.payments.find(params[:id]), with: Entities::PaymentEntity }
      end
    end
  end
end
