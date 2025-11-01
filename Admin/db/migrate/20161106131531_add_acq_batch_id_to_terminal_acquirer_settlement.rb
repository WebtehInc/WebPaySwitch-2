class AddAcqBatchIdToTerminalAcquirerSettlement < ActiveRecord::Migration
  def change
    add_column :terminal_acquirer_settlements, :acq_batch_id, :integer
  end
end
