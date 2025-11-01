class AddPinKeyToAcquirers < ActiveRecord::Migration
  def change
    add_column :acquirers, :pin_key_label, :string
    add_column :acquirers, :pin_key_value, :string
    add_column :acquirers, :pin_key_kcv, :string
    add_column :acquirers, :mac_key_label, :string
    add_column :acquirers, :mac_key_value, :string
    add_column :acquirers, :mac_key_kcv, :string
  end
end
