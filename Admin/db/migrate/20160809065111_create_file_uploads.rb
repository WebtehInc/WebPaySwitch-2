class CreateFileUploads < ActiveRecord::Migration
  def change
    create_table :file_uploads do |t|
      t.references :merchant
      t.references :terminal
      t.references :transaction

      t.string :original_file_name
      t.string :file_path
      t.string :status

      t.boolean :is_encrypted
      t.string :encryption_key

      t.timestamps null: false
    end
  end
end
