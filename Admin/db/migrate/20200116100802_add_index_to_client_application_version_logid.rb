class AddIndexToClientApplicationVersionLogid < ActiveRecord::Migration[5.2]
  def change
    add_index :client_application_versions, :logid
  end
end
