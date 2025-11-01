class AdaptTerminalAcquirerSettlementsToAcqTransactionTypeScheme < ActiveRecord::Migration[4.2]
  def change
    rename_column :terminal_acquirer_settlements, :refund_amount, :purchase_rev_amount
    rename_column :terminal_acquirer_settlements, :refund_count,  :purchase_rev_count

    rename_column :terminal_acquirer_settlements, :void_amount,   :authorize_rev_amount
    rename_column :terminal_acquirer_settlements, :void_count,    :authorize_rev_count

    add_column :terminal_acquirer_settlements, :refund_amount, :integer, default: 0
    add_column :terminal_acquirer_settlements, :refund_count,  :integer, default: 0

    add_column :terminal_acquirer_settlements, :refund_rev_amount, :integer, default: 0
    add_column :terminal_acquirer_settlements, :refund_rev_count,  :integer, default: 0

    add_column :terminal_acquirer_settlements, :capture_rev_amount, :integer, default: 0
    add_column :terminal_acquirer_settlements, :capture_rev_count,  :integer, default: 0
  end
end
