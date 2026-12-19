module Ledger
  # Единственное место, где меняется баланс. Баланс блокируется (SELECT ... FOR UPDATE),
  # каждое движение пишется в журнал. Уникальный индекс журнала не даёт провести операцию дважды.
  #
  #   UpdateBalance.new.call(balance:, reference: payment, entries: { payment: 100, payment_fee: -3 })
  class UpdateBalance
    include Dry::Monads[:result]

    def call(balance:, reference:, entries:)
      entries = entries.reject { |_, amount| amount.zero? }

      balance.with_lock do
        next Failure(:insufficient_funds) if (balance.amount + entries.values.sum).negative?

        running = balance.amount
        entries.each do |entry_type, amount|
          running += amount
          balance.ledger_entries.create!(reference:, entry_type:, amount:, balance_after: running)
        end
        balance.update!(amount: running)
        Success(balance)
      end
    end
  end
end
