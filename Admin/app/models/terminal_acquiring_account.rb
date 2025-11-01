class TerminalAcquiringAccount < ActiveRecord::Base

  has_paper_trail meta: {
    :acquirer_id => lambda{ |record| record.acquirer_id },
    :merchant_id => lambda{ |record| record.merchant_id }
  }
  has_many :audit_logs, as: :versionable,
    foreign_key: :item_id, foreign_type: :item_type


  belongs_to :terminal
  belongs_to :acquirer
  belongs_to :merchant
  has_many :transactions

  has_many :terminal_acquirer_settlements


  STATUSES = [ 'active', 'inactive' ]

  attr_accessor :acquirer_logid


  with_options if: lambda{|t| t.active?} do |o|
    o.validates :acquirer_id, :terminal_id, :merchant_id, presence: true
    o.validates :acquirer_logid, on: :create, presence: true
    o.validates :tid, :mid, :mcc, :name, :city, :country, :postal_code,
      presence: true

    o.validate :validate_tid_uniqueness

  end
  validates :logid, uniqueness: {
    scope: :terminal_id,
    message: "logid of tacq should be unique for terminal"
  }, presence: true

  validates :status, inclusion: { in: STATUSES },
    if: Proc.new { |a| a.status_changed? }

  validate :validate_merchant_id_same_as_terminal

  [:validate].each do |callback|
    send(callback) do |obj|
      ActiveRecord::HookRegistryRunner[obj, callback]
    end
  end


  delegate :logid, to: :acquirer, prefix: true, allow_nil: true


  def active?
    status == 'active'
  end

  def self.hook_registry
    @hook_registry ||= ModuleRegistry.new
  end

  def self.ransackable_attributes(_auth_object = nil)
    self.new.attributes.keys
  end

  def self.ransackable_associations(_auth_object = nil)
    @ransackable_associations ||= reflect_on_all_associations.map { |a| a.name.to_s }
  end

  private

  def validate_acquirer_logid
    errors.add(:acquirer_logid, 'does not match known acquirers') unless Acquirer.pluck(:logid).include?(acquirer_logid)
  end

  def validate_merchant_id_same_as_terminal
    terminal_merchant_id = terminal&.merchant_id
    return unless terminal_merchant_id

    unless terminal_merchant_id == merchant_id
      errors.add(:merchant_id, "must be equal to terminals' merchant_id: tacq.merchant_id=#{merchant_id} terminal.merchant_id=#{terminal_merchant_id}")
    end
  end

  def validate_tid_uniqueness
    tid_count = TerminalAcquiringAccount.
      where(acquirer_id: acquirer_id, tid: tid, status: 'active').
      where.not(id: id).
      count

    errors.add(:tid, 'has already been taken') if tid_count > 0
  end

end
