class AddTimezoneToAdminUser < ActiveRecord::Migration[5.2]
  def change
    add_column :admin_users, :timezone, :string
  end
end
