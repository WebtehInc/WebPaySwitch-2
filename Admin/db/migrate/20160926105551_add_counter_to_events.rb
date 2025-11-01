class AddCounterToEvents < ActiveRecord::Migration
  def change
    add_column :events, :counter, :integer, default: 1
  end
end
