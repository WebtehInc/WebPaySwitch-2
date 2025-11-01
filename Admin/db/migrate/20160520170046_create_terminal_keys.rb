class CreateTerminalKeys < ActiveRecord::Migration
  def change
    create_table :terminal_keys do |t|
      t.references :merchant
      t.references :terminal, index: true, foreign_key: true

      t.string :kind

      t.string :kcv
      t.string :value

      t.timestamps null: false
    end
  end
end
