class ExtendSizeOfTacqTid < ActiveRecord::Migration[5.2]
  def up
    change_column :terminal_acquiring_accounts, :tid, :string, :limit => 255
  end

  def down
    change_column :terminal_acquiring_accounts, :tid, :string, :limit => 16
  end
end
