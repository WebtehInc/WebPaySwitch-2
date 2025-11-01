class AddRrnSequence < ActiveRecord::Migration
  def change
    execute 'CREATE SEQUENCE transaction_reference_number_seq START 20000;'
  end
end
