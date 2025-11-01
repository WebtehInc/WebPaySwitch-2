class TransactionLog < ApplicationRecord
  belongs_to :trx, foreign_key: "transaction_id", class_name: "Transaction"
  belongs_to :terminal
  belongs_to :merchant
  belongs_to :client_application_version

  # attribute :log, :compressed_hash

  scope :offline_declines, lambda{
    where(offline: true).where.not(status: 'approved')
  }

  def amount_money
    @amount_money ||= Money.new(amount, currency_alpha)
  end

  def currency_alpha
    Money::Currency.find_by_iso_numeric(currency)&.iso_code || 'N/A'
  end

  def self.ransackable_attributes(_auth_object = nil)
    self.new.attributes.keys
  end

  def self.ransackable_associations(_auth_object = nil)
    @ransackable_associations ||= reflect_on_all_associations.map { |a| a.name.to_s }
  end

end
