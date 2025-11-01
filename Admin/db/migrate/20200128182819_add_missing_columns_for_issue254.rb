class AddMissingColumnsForIssue254 < ActiveRecord::Migration[5.2]
  def change
    add_column :transactions, :client_application_version_id, :integer
    add_column :transactions, :cardholder_authentication, :string
    add_column :transactions, :card_data_entry, :string
  end
end
