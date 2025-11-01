class Terminal < ActiveRecord::Base

  has_paper_trail meta: {
    :merchant_id => lambda{ |record| record.merchant_id }
  }
  has_many :audit_logs, as: :versionable,
    foreign_key: :item_id, foreign_type: :item_type


  has_many :terminal_acquiring_accounts
  has_many :terminal_keys
  has_many :acquirers, through: :terminal_acquiring_accounts
  has_many :transactions

  has_many :events
  has_many :terminal_settlements
  has_many :terminal_acquirer_settlements

  belongs_to :merchant

  attr_accessor :tmk, :tmk_kcv

  scope :not_settled_terminals, -> { where('last_settlement_at < ? AND last_configure_terminal_at IS NOT NULL', 4.days.ago) }

  STATUSES = [ 'active', 'inactive' ]
  LOCATION_INDICATORS = ['merchant', 'off-merchant', 'cardholder', 'e-commerce']

  before_validation :set_authenticity_token_and_secret
  before_save :increment_version
  after_save :set_tmk_in_terminal_keys

  with_options if: lambda{|t| t.active?} do |o|
    o.validates :merchant_id, presence: true
    o.validates :default_acquirer_logid, :load_balancer, :installment_options,
      presence: true

    o.validates :location_indicator, inclusion: { in: LOCATION_INDICATORS }
    o.validates :status, inclusion: { in: STATUSES}
    o.validates :authenticity_token, uniqueness: true

    o.validate :validate_default_acquirer_logid

    o.validate :valid_tacqs
  end

  [:validate, :before_save].each do |callback|
    send(callback) do |obj|
      ActiveRecord::HookRegistryRunner[obj, callback]
    end
  end

  def terminal_parameters_json=(attrs)
    if attrs.is_a?(String)
      attrs = JSON.parse(attrs)
    end
    self.terminal_parameters = attrs
  end

  def terminal_parameters_json
    (terminal_parameters || {}).to_json
  end

  def active?
    status == 'active'
  end

  def key kind
    kind = kind.to_s
    terminal_keys.where(kind: kind).first
  end

  def tmk # rubocop:disable Lint/DuplicateMethods
    @tmk || key(:tmk)&.value
  end

  def tmk_kcv # rubocop:disable Lint/DuplicateMethods
    @tmk_kcv || key(:tmk)&.kcv
  end

  def self.hook_registry
    @hook_registry ||= ModuleRegistry.new
  end

  def self.security_profiles
    csv_string = InfoSwitch.get_env('SECURITY_PROFILES')
    csv_string.split(',').map(&:strip)
  end

  ransacker :terminal_parameters do
    Arel.sql("terminal_parameters::text")
  end

  def self.ransackable_attributes(_auth_object = nil)
    self.new.attributes.keys
  end

  def self.ransackable_associations(_auth_object = nil)
    @ransackable_associations ||= reflect_on_all_associations.map { |a| a.name.to_s }
  end

  private

  def set_tmk_in_terminal_keys
    return true if tmk.blank? && tmk_kcv.blank? && key(:tmk)&.value.blank?

    tmk_key = key(:tmk) || TerminalKey.new
    tmk_key.attributes = {
      terminal_id: prefetch_pk!,
      merchant_id: merchant_id,
      kind: 'tmk',
      value: tmk,
      kcv: tmk_kcv
    }
    tmk_key.save!
    tmk_key
  end

  def increment_version
    self.parameter_version_host = parameter_version_host + 1
  end

  def validate_default_acquirer_logid
    errors.add(:default_acquirer_logid, 'does not match known acquirers') unless Acquirer.pluck(:logid).include?(default_acquirer_logid)
  end

  def set_authenticity_token_and_secret
    self.authenticity_token = Digest::SHA2.hexdigest TestableSecureRandom.base64 if authenticity_token.blank?
    self.secret = TestableSecureRandom.base64 if secret.blank?
  end

  def valid_tacqs
    invalid_tacqs = terminal_acquiring_accounts.filter{|tacq| not tacq.valid?}

    if invalid_tacqs.any?
      errors.add(:base, "Following terminal acquiring accounts must be valid: #{invalid_tacqs.map(&:logid).join(', ')}}")
    end
  end
end
