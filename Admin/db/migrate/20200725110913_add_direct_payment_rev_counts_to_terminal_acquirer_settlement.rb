class AddDirectPaymentRevCountsToTerminalAcquirerSettlement < ActiveRecord::Migration[5.2]
  def change
    add_column :terminal_acquirer_settlements, :direct_payment_rev_count, :integer
    add_column :terminal_acquirer_settlements, :direct_payment_rev_amount, :integer
  end
end
