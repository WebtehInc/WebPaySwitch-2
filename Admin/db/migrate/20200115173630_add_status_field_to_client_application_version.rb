class AddStatusFieldToClientApplicationVersion < ActiveRecord::Migration[5.2]
  def change
    add_column :client_application_versions, :status, :string, default: 'active'
  end
end
