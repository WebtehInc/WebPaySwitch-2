class RenameIssuerLogidToIssuerLogidCsv < ActiveRecord::Migration[5.2]
  def change
    rename_column :acquirers, :issuer_logid, :issuer_logid_csv
  end
end
