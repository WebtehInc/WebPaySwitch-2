class CreateEvents < ActiveRecord::Migration
  def change
    create_table :events do |t|
      # basic references
      t.references :merchant
      t.references :terminal
      t.references :transaction

      # generic references
      t.string   :reference_class
      t.integer  :reference_id

      # generic error attributes
      t.text     :data

      # kind of error
      t.string   :error_class
      t.string   :error_message
      t.string   :severity, default: 'error'

      # where it happened?
      t.string   :worker

      # backtrace & it's hash (for search)
      t.text     :backtrace
      t.string   :backtrace_hash

      # the HTTP request, masked
      t.text     :request

      t.timestamps
    end
  end
end
