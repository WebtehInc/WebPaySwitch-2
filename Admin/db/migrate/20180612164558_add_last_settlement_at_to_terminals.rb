class AddLastSettlementAtToTerminals < ActiveRecord::Migration[4.2]
  def change
    add_column :terminals, :last_settlement_at, :timestamp
  end
end
