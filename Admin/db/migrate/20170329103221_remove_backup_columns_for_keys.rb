class RemoveBackupColumnsForKeys < ActiveRecord::Migration
  def change
    remove_column :terminal_keys, :backup_value
    remove_column :terminals, :backup_tmk_label
    remove_column :terminals, :backup_tmk_value
  end
end
