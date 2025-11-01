class KeyLabelMigrationTerminalKeys < ActiveRecord::Migration
  def change
    rename_column :terminal_keys, :value, :backup_value
    add_column :terminal_keys, :value, :string
  end
end
