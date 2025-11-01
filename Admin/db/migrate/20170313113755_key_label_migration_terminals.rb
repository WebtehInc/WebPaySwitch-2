class KeyLabelMigrationTerminals < ActiveRecord::Migration
  def change
    rename_column :terminals, :tmk_label, :backup_tmk_label
    rename_column :terminals, :tmk_value, :backup_tmk_value
    add_column :terminals, :tmk, :string
  end
end
