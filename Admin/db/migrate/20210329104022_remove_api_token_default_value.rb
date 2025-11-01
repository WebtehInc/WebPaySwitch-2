class RemoveApiTokenDefaultValue < ActiveRecord::Migration[5.2]
  change_column_default(:admin_users, :api_token, nil)
end
