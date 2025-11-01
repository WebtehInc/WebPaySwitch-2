class AddExpirableToAdminUser < ActiveRecord::Migration
  def change
    add_column :admin_users, :last_activity_at, :datetime
    add_column :admin_users, :expired_at, :datetime

    add_index :admin_users, :last_activity_at
    add_index :admin_users, :expired_at
  end
end
