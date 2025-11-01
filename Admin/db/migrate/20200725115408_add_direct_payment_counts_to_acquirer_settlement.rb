class AddDirectPaymentCountsToAcquirerSettlement < ActiveRecord::Migration[5.2]
  def change
    add_column :acquirer_settlements, :direct_payment_rev_count, :integer
    add_column :acquirer_settlements, :direct_payment_rev_amount, :integer
    add_column :acquirer_settlements, :direct_payment_count, :integer
    add_column :acquirer_settlements, :direct_payment_amount, :integer
  end
end
