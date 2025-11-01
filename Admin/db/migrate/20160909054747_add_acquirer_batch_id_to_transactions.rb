class AddAcquirerBatchIdToTransactions < ActiveRecord::Migration
  def change
    rename_column :transactions, :acq_batch_id, :tacq_batch_id
    add_column :transactions, :acq_batch_id, :integer
    add_column :transactions, :business_date, :string
  end
end
