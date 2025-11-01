class AddDirectPaymentCountsToTerminalSettlement < ActiveRecord::Migration[5.2]
  def change
    add_column :terminal_settlements, :direct_payment_count, :integer
    add_column :terminal_settlements, :direct_payment_amount, :integer
  end
end
