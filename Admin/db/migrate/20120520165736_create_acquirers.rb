class CreateAcquirers < ActiveRecord::Migration
  def change
    create_table :acquirers do |t|
      t.string :logid
      t.string :issuer_logid
      t.string :name

      t.boolean :manages_link_uptime
      t.string :jsecmodule_url
      t.string :jsecmodule_node

      t.string :gateway, limit: 30
      t.string :dcc_provider, limit: 30

      t.timestamps null: false
    end
  end
end
