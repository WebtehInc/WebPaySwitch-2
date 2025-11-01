class AddLogidToTerminalAcquiringAccounts < ActiveRecord::Migration[5.0]
  def change
    add_column :terminal_acquiring_accounts, :logid, :string
  end
end
