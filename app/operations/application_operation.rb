class ApplicationOperation
  include Dry::Monads[:result, :do]

  private

  def validate(contract, params)
    result = contract.new.call(params)
    result.success? ? Success(result.to_h) : Failure([:validation_failed, result.errors.to_h])
  end

  def fingerprint(values) = Digest::SHA256.hexdigest(values.sort.to_json)

  # Success(nil), если ключ новый; Success(запись), если это повтор того же запроса.
  def find_replay(scope, idempotency_key, values)
    record = scope.find_by(idempotency_key:)
    return Success(nil) if record.nil?

    record.request_fingerprint == fingerprint(values) ? Success(record) : Failure([:idempotency_conflict])
  end

  def check_account(merchant, currency, amount, limit:)
    balance = merchant.balances.find_by(currency:)
    return Failure([:currency_not_enabled]) if balance.nil?

    max = balance.public_send(limit)
    max && amount > max ? Failure([:amount_limit_exceeded]) : Success(balance)
  end
end
