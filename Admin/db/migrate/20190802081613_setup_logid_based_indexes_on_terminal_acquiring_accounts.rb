class SetupLogidBasedIndexesOnTerminalAcquiringAccounts < ActiveRecord::Migration[5.0]
  def change
    add_index "terminal_acquiring_accounts", ["terminal_id", "logid"], using: :btree, unique: true
    remove_index 'terminal_acquiring_accounts', name: 'index_terminal_acquiring_accounts_on_terminal_id', column: 'terminal_id'
  end
end
