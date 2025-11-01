class AddAddressToTerminalAcquiringAccount < ActiveRecord::Migration
  def change
    add_column :terminal_acquiring_accounts, :address, :string
  end
end
