class AddSecurityProfileToTerminals < ActiveRecord::Migration[5.2]
  def change
    add_column :terminals, :security_profile, :string
  end
end
