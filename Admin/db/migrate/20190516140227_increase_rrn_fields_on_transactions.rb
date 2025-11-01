class IncreaseRrnFieldsOnTransactions < ActiveRecord::Migration[4.2]
  def change
    change_column :transactions, :reference_number, :bigint
    change_column :transactions, :acq_reference_number, :bigint
  end
end
