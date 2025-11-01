class RemoveForeignKeysFromTransactions < ActiveRecord::Migration
  def change
    remove_foreign_key "transactions", "acquirers"
    remove_foreign_key "transactions", "merchants"
    remove_foreign_key "transactions", "terminal_acquiring_accounts"
    remove_foreign_key "transactions", "terminals"
  end
end
