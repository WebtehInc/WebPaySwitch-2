class ClientApplicationVersion < ActiveRecord::Base

  STATUSES = ['active', 'inactive', 'deprecated']
  CLIENT_TYPES = [ 'classic attended', 'classic unattended', 'mpos', 'soft pos', 'classic undef', 'host' ]

  has_paper_trail
  has_many :audit_logs, as: :versionable,
    foreign_key: :item_id, foreign_type: :item_type

  has_many :terminals, foreign_key: :application_version, primary_key: :logid

  validates :logid, :name, presence: true, uniqueness: true
  validates :status, presence: true, inclusion: { in: STATUSES }
  validates :client_type, presence: true, inclusion: { in: CLIENT_TYPES }

  ransacker :callbacks do
    Arel.sql("callbacks::text")
  end

  ransacker :parameters do
    Arel.sql("parameters::text")
  end

  def self.ransackable_attributes(_auth_object = nil)
    [:has_callbacks, :has_parameters]
    self.new.attributes.keys
  end

  def self.ransackable_associations(_auth_object = nil)
    @ransackable_associations ||= reflect_on_all_associations.map { |a| a.name.to_s }
  end

  def self.ransackable_scopes(_auth_object = nil)
    [:has_callbacks_in, :has_parameters_in]
  end

  def self.ransackable_scopes_skip_sanitize_args
    [:has_callbacks_in, :has_parameters_in]
  end

  private

  def json_column_types_validator
    errors.add(:callbacks,  'must be a json array') unless silent_json_parse(callbacks).is_a?(Array)
    errors.add(:parameters, 'must be a json hash')  unless silent_json_parse(parameters).is_a?(Hash)
  end

  def cast_json_columns_from_string
    self.callbacks  = silent_json_parse(callbacks)
    self.parameters = silent_json_parse(parameters)
  end

  def silent_json_parse obj
    JSON.parse(obj)
  rescue
    obj
  end

end
