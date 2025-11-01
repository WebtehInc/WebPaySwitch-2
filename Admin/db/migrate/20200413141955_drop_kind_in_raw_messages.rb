class DropKindInRawMessages < ActiveRecord::Migration[5.2]
  def change
    remove_column :raw_messages, :kind
  end
end
