class CreateClientApplicationVersions < ActiveRecord::Migration[5.2]
  def change
    create_table :client_application_versions do |t|
      t.string :logid
      t.string :name

      t.json :callbacks,  default: []
      t.json :parameters, default: {}

      t.integer :active_terminals_count, default: -1

      t.timestamps
    end
  end
end
