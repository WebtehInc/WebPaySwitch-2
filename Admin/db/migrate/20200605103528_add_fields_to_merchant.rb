class AddFieldsToMerchant < ActiveRecord::Migration[5.2]
  def change
    add_column :merchants, :callbacks, :json, default: []
    add_column :merchants, :custom_attributes, :json, default: {}
  end
end
