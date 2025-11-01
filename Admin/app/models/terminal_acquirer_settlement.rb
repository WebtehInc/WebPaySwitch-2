class TerminalAcquirerSettlement < ActiveRecord::Base
  belongs_to :terminal
  belongs_to :merchant
  belongs_to :acquirer
  belongs_to :terminal_acquiring_account

  def self.ransackable_attributes(_auth_object = nil)
    self.new.attributes.keys
  end

  def self.ransackable_associations(_auth_object = nil)
    @ransackable_associations ||= reflect_on_all_associations.map { |a| a.name.to_s }
  end
end
