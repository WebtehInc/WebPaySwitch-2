class CreateExchangeRates < ActiveRecord::Migration
  def change
    create_table :exchange_rates do |t|
      # eurofxref, hnb, ...
      t.string :provider

      # the currency
      t.integer :base_currency
      t.integer :target_currency
      t.float   :rate

      t.timestamps null: false
    end
  end
end
