class AdminUser < ActiveRecord::Base
  has_paper_trail(
    ignore: [
      :last_sign_in_at, :current_sign_in_at, :last_sign_in_ip, :current_sign_in_ip, :sign_in_count, :remember_created_at,
      :updated_at
    ],
    skip: [
      :encrypted_password, :reset_password_token, :confirmation_token, :unlock_token, :unique_session_id
    ],
    meta: {
      :acquirer_id => lambda{ |record| record.acquirer_id },
      :merchant_id => lambda{ |record| record.merchant_id }
    }
  )
  has_many :audit_logs, as: :versionable,
    foreign_key: :item_id, foreign_type: :item_type

  has_many :audit_logs_by_user, foreign_key: :admin_user_id, class_name: 'AuditLog'


  # Include default devise modules. Others available are:
  # :confirmable, :lockable, :timeoutable and :omniauthable
  devise :database_authenticatable,
         :recoverable, :rememberable, :trackable, :validatable, :lockable, :timeoutable,
         :password_expirable, :password_archivable, :session_limitable, :expirable

  belongs_to :merchant
  belongs_to :acquirer

  # validates password
  message = "Your password must contain a capital letter, two numbers, a symbol,<br/>an inspiring message, a spell, a gang sign, a hieroglyph and the blood of a virgin".html_safe
  message = "Your password must contain a capital letter, a small letter and a number.".html_safe
  validates :password,
    :presence => true,
    :length => 8..30,
    :format => { with: /(?=.*\d)(?=.*[a-z])(?=.*[A-Z])/, message: message },
    :confirmation => true,
    :if => :password_required?


  ROLES = ['super', 'merchant_admin', 'acquirer_admin']

  validates :role, inclusion: ROLES,
    on: :create

  validate :validate_role_vs_scope

  validate :timezone_exists

  before_create :generate_api_token_uuid

  alias_method :authenticate, :valid_password?

  def unlock_user!
    update(
      last_activity_at: Time.now, expired_at: nil, # expirable
    )
    unlock_access!
  end

  def scope_hash
    @scope_hash ||= begin
      rv = {}
      rv[:merchant_id] = merchant_id if merchant_id
      rv[:acquirer_id] = acquirer_id if acquirer_id
      rv
    end
  end

  def super?
    role == 'super'
  end

  def merchant_scoped? record_id
    if record_id == :index || record_id == :create
      !!merchant_id
    else
      !!merchant_id && record_id == merchant_id
    end
  end

  def acquirer_scoped? record_id
    if record_id == :index || record_id == :create
      !!acquirer_id
    else
      !!acquirer_id && record_id == acquirer_id
    end
  end

  def merchant_admin?
    role == 'merchant_admin'
  end

  def acquirer_admin?
    role == 'acquirer_admin'
  end

  def to_token_payload
    {email: email, api_token: api_token}
  end

  def self.ransackable_attributes(_auth_object = nil)
    self.new.attributes.keys
  end

  def self.ransackable_associations(_auth_object = nil)
    @ransackable_associations ||= reflect_on_all_associations.map { |a| a.name.to_s }
  end

  private

  def validate_role_vs_scope
    if role == 'super'
      errors.add(:merchant_id, 'must be blank') if merchant_id
      errors.add(:acquirer_id, 'must be blank') if acquirer_id
    else
      if role =~ /merchant_?/
        errors.add(:merchant_id, 'must not be blank') unless merchant_id
        errors.add(:acquirer_id, 'must be blank') if acquirer_id
      elsif role =~ /acquirer_?/
        errors.add(:merchant_id, 'must be blank') if merchant_id
        errors.add(:acquirer_id, 'must not be blank') unless acquirer_id
      end
    end
  end

  def password_required?
    !persisted? || !password.blank? || !password_confirmation.blank?
  end

  def generate_api_token_uuid
    self.api_token ||= SecureRandom.uuid
  end

  def timezone_exists
    return if timezone? && ActiveSupport::TimeZone[timezone].present?
    errors.add(:timezone, "does not exist")
  end
end
