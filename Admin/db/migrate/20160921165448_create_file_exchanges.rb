class CreateFileExchanges < ActiveRecord::Migration
  def change
    create_table :file_exchanges do |t|
      # allows user access
      t.references :merchant, index: true, foreign_key: true
      t.references :acquirer, index: true, foreign_key: true

      # generic references
      t.string :reference_class
      t.integer :reference_id

      # input/output, purpose
      t.string :direction
      t.string :description

      # file and operation status
      t.integer :file_size
      t.integer :record_count
      t.string :file_name
      t.string :file_path
      t.string :status
      t.json :meta_data, default: {}

      t.timestamps null: false
    end
  end
end
