require "rails_helper"

RSpec.describe Ledger::UpdateBalance do
  let(:merchant) { create(:merchant, brl: 1_000) }
  let(:balance) { merchant.balances.first }
  let(:payment) { create(:payment, merchant:) }

  def call(entries) = described_class.new.call(balance:, reference: payment, entries:)

  it "меняет баланс и пишет журнал с нарастающим итогом" do
    expect(call(payment: 500, payment_fee: -20)).to be_success
    expect(balance.reload.amount).to eq 1_480
    expect(balance.ledger_entries.order(:id).pluck(:entry_type, :amount, :balance_after))
      .to eq [["payment", 500, 1_500], ["payment_fee", -20, 1_480]]
  end

  it "не уводит баланс в минус" do
    expect(call(payout: -1_001).failure).to eq :insufficient_funds
    expect(balance.reload.amount).to eq 1_000
    expect(LedgerEntry.count).to eq 0
  end

  it "не проводит одну операцию дважды" do
    call(payment: 500)
    expect { Balance.transaction(requires_new: true) { call(payment: 500) } }.to raise_error(ActiveRecord::RecordNotUnique)
    expect(balance.reload.amount).to eq 1_500
  end

  it "не даёт менять записи журнала" do
    call(payment: 500)
    expect { LedgerEntry.last.update!(amount: 1) }.to raise_error(ActiveRecord::ReadOnlyRecord)
  end
end
