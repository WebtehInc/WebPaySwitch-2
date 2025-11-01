class CreateRawMessages < ActiveRecord::Migration
  def change
    create_table :raw_messages do |t|
      t.references :transaction, index: true

      t.string :direction
      t.string :kind
      t.text :encrypted
      t.string :db_key_label

      t.timestamps null: false
    end
  end
end
