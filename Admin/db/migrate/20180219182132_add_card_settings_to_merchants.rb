class AddCardSettingsToMerchants < ActiveRecord::Migration[4.2]
  def change
    add_column :merchants, :card_settings, :text
  end
end
