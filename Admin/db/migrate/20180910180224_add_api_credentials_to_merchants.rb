class AddApiCredentialsToMerchants < ActiveRecord::Migration[4.2]
  def change
    add_column :merchants, :authenticity_token, :string
    add_column :merchants, :api_secret, :string
  end
end
