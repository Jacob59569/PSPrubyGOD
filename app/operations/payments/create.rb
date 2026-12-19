module Payments
  # Создать запись -> выбрать шлюз -> отправить.
  # Success({ record:, replayed: }) либо Failure([code, details]).
  class Create < ApplicationOperation
    def call(merchant:, params:, idempotency_key:)
      values = yield validate(CreateContract, params)
      replay = yield find_replay(merchant.payments, idempotency_key, values)
      return Success(record: replay, replayed: true) if replay

      yield check_account(merchant, values[:currency], values[:amount], limit: :max_payment_amount)

      begin
        payment = merchant.payments.create!(**values, idempotency_key:, request_fingerprint: fingerprint(values),
                                                      fee_amount: merchant.payment_fee(values[:amount]))
      rescue ActiveRecord::RecordNotUnique
        # Параллельный запрос с тем же ключом успел первым.
        replay = yield find_replay(merchant.payments, idempotency_key, values)
        return Success(record: replay, replayed: true)
      end

      Cascade.new.call(payment)
      Success(record: payment.reload, replayed: false)
    end
  end
end
