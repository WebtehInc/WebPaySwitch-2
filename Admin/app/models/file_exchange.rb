class FileExchange < ActiveRecord::Base
  belongs_to :merchant
  belongs_to :acquirer

  def self.ransackable_attributes(_auth_object = nil)
    self.new.attributes.keys
  end

  def self.ransackable_associations(_auth_object = nil)
    @ransackable_associations ||= reflect_on_all_associations.map { |a| a.name.to_s }
  end
end
