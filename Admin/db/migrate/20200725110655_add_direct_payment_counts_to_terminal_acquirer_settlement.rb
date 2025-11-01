class AddDirectPaymentCountsToTerminalAcquirerSettlement < ActiveRecord::Migration[5.2]
  def change
    add_column :terminal_acquirer_settlements, :direct_payment_count, :integer
    add_column :terminal_acquirer_settlements, :direct_payment_amount, :integer
  end
end
