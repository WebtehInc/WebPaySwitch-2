class CreateTerminalSettlements < ActiveRecord::Migration
  def change
    create_table :terminal_settlements do |t|
      t.references :merchant, index: true, foreign_key: true
      t.references :terminal, index: true, foreign_key: true

      t.string  :status
      t.integer :batch_id

      t.integer :authorize_amount, default: 0
      t.integer :authorize_count, default: 0

      t.integer :purchase_amount, default: 0
      t.integer :purchase_count, default: 0

      t.integer :capture_amount, default: 0
      t.integer :capture_count, default: 0

      t.integer :void_amount, default: 0
      t.integer :void_count, default: 0

      t.integer :refund_amount, default: 0
      t.integer :refund_count, default: 0

      t.timestamps null: false
    end
  end
end
