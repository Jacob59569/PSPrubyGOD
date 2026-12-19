module API
  module V1
    class Balances < Grape::API
      before { authenticate_merchant! }

      desc "Балансы мерчанта"
      get :balances do
        { balances: current_merchant.balances.order(:currency).map { |b| { currency: b.currency, amount: b.amount } } }
      end
    end
  end
end
