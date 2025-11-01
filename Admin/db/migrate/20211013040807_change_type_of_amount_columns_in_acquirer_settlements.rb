class ChangeTypeOfAmountColumnsInAcquirerSettlements < ActiveRecord::Migration[5.2]
  def change
    change_column(:acquirer_settlements, :authorize_amount, :bigint)
    change_column(:acquirer_settlements, :purchase_amount, :bigint)
    change_column(:acquirer_settlements, :capture_amount, :bigint)
    change_column(:acquirer_settlements, :void_amount, :bigint)
    change_column(:acquirer_settlements, :refund_amount, :bigint)
    change_column(:acquirer_settlements, :direct_payment_rev_amount, :bigint)
    change_column(:acquirer_settlements, :direct_payment_amount, :bigint)
  end
end
