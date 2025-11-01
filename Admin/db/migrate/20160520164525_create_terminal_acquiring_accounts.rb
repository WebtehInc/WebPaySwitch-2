class CreateTerminalAcquiringAccounts < ActiveRecord::Migration
  def change
    create_table :terminal_acquiring_accounts do |t|
      t.references :merchant
      t.references :terminal, index: true, foreign_key: true
      t.references :acquirer, index: true, foreign_key: true

      t.string :tid,  limit: 16
      t.string :mid,  limit: 16

      t.string :mcc,  limit: 4
      t.string :name, limit: 23    # per ISO spec
      t.string :city, limit: 15    # per ISO spec
      t.string :country, limit: 2  # per ISO spec
      t.string :postal_code, limit: 10  # per ISO spec

      t.string :status, limit: 20

      t.integer :batch_id, default: 1

      t.timestamps null: false
    end
  end
end
