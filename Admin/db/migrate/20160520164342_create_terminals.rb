class CreateTerminals < ActiveRecord::Migration
  def change
    create_table :terminals do |t|
      t.references :merchant, index: true, foreign_key: true

      t.string :name
      t.string :tid
      t.string :mid
      t.string :status

      t.string :load_balancer
      t.string :default_acquirer_logid
      t.boolean :debug, default: false

      # security
      t.string :authenticity_token
      t.string :secret

      # attributes
      t.boolean :attended, default: true
      t.string :location_indicator, default: 'merchant' # 'merchant', 'off-merchant', 'cardholder'

      # cryptography
      t.string :tmk_kcv
      t.string :tmk_label
      t.string :tmk_value

      # terminal health
      t.string :application_version
      t.datetime :last_configure_terminal_at
      t.integer :parameter_version_terminal

      # working variables
      t.integer :parameter_version_host, default: 0
      t.json :terminal_parameters, default: {}
      t.integer :batch_id, default: 1

      t.timestamps null: false
    end
  end
end
