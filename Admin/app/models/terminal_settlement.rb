class TerminalSettlement < ActiveRecord::Base
  belongs_to :terminal
  belongs_to :merchant

  has_paper_trail meta: {
    :merchant_id => lambda{ |record| record.merchant_id }
  }
  has_many :audit_logs, as: :versionable,
    foreign_key: :item_id, foreign_type: :item_type

  RESOLVABLE_STATUSES = ['mismatch', 'error']

  scope :failed, lambda{where(status: RESOLVABLE_STATUSES)}

  def mark_resolved!
    update_attribute :status, "#{status}-resolved" if resolvable?
  end

  def resolvable?
    RESOLVABLE_STATUSES.include?(status)
  end

  def self.ransackable_attributes(_auth_object = nil)
    self.new.attributes.keys
  end

  def self.ransackable_associations(_auth_object = nil)
    @ransackable_associations ||= reflect_on_all_associations.map { |a| a.name.to_s }
  end
end
