class AddSqlQueryToFileExchange < ActiveRecord::Migration
  def change
    add_column :file_exchanges, :sql_query, :string
  end
end
