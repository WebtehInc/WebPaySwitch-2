class AddInstallmentsSupportToTerminals < ActiveRecord::Migration
  def change
    add_column :terminals, :installment_options, :string, default: 'DummyInstallments'
  end
end
