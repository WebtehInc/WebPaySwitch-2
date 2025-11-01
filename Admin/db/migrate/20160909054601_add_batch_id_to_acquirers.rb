class AddBatchIdToAcquirers < ActiveRecord::Migration
  def change
    add_column :acquirers, :batch_id, :integer, default: 1
    add_column :acquirers, :business_date, :string
  end
end
