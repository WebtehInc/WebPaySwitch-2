class AddClientTypeToClientApplicationVersion < ActiveRecord::Migration[5.2]
  def change
    add_column :client_application_versions, :client_type, :string
  end
end
