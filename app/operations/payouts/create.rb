module Payouts
  # Списать деньги и создать выплату одной транзакцией -> отправить провайдеру.
  # Каскада для выплат нет намеренно: ошибка в нём означает двойную отправку денег.
  class Create < ApplicationOperation
    def call(merchant:, params:, idempotency_key:)
      values = yield validate(CreateContract, params)
      replay = yield find_replay(merchant.payouts, idempotency_key, values)
      return Success(record: replay, replayed: true) if replay

      balance = yield check_account(merchant, values[:currency], values[:amount], limit: :max_payout_amount)
      account = yield route(values)

      begin
        payout = yield reserve(merchant, balance, account, values, idempotency_key)
      rescue ActiveRecord::RecordNotUnique
        replay = yield find_replay(merchant.payouts, idempotency_key, values)
        return Success(record: replay, replayed: true)
      end

      ApplyStatus.new.call(payout:, response: account.client_gateway.payout(payout))
      Success(record: payout.reload, replayed: false)
    end

    private

    def route(values)
      account = RoutingRule.accounts_for(direction: "payout", currency: values[:currency],
                                         country: values[:country], amount: values[:amount]).first
      account ? Success(account) : Failure([:no_route])
    end

    def reserve(merchant, balance, account, values, idempotency_key)
      result = nil
      Payout.transaction do
        payout = merchant.payouts.create!(**values, provider_account: account, idempotency_key:,
                                                    request_fingerprint: fingerprint(values),
                                                    fee_amount: merchant.payout_fee(values[:amount]))
        debit = Ledger::UpdateBalance.new.call(
          balance:, reference: payout, entries: { payout: -payout.amount, payout_fee: -payout.fee_amount }
        )
        result = debit.success? ? Success(payout) : Failure([debit.failure])
        raise ActiveRecord::Rollback if debit.failure?
      end
      result
    end
  end
end
