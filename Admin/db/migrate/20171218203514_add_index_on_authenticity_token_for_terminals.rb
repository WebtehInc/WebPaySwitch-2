class AddIndexOnAuthenticityTokenForTerminals < ActiveRecord::Migration[4.2]
  def change
    add_index 'terminals', 'authenticity_token'
  end
end
