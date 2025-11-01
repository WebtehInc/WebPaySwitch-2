class RenameTmkInTerminals < ActiveRecord::Migration[5.2]
  def change
    rename_column :terminals, :tmk,     :old_tmk_not_in_use
    rename_column :terminals, :tmk_kcv, :old_tmk_kcv_not_in_use
  end
end
