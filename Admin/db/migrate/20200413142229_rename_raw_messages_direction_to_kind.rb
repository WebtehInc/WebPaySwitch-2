class RenameRawMessagesDirectionToKind < ActiveRecord::Migration[5.2]
  def change
    rename_column :raw_messages, :direction, :kind
  end
end
