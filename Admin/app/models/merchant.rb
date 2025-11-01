# frozen_string_literal: true

class Merchant < ActiveRecord::Base
  has_paper_trail meta: { merchant_id: ->(record) { record.id } }
  has_many :audit_logs, as: :versionable,
                        foreign_key: :item_id, foreign_type: :item_type

  has_many :transactions
  has_many :terminals
  has_many :terminal_acquiring_accounts
  has_many :terminal_settlements
  has_many :terminal_keys

  validates :name, presence: true, uniqueness: true

  # this enables us to add validation code to modules
  [:validate].each do |hook_method|
    # when this is completely resolved. it looks like this:
    # validate do
    #   # validation code provided by HookRegistryRunner
    # end
    #
    # ActiveRecord supports adding hooks through blocks of code
    send(hook_method) do |obj|
      ActiveRecord::HookRegistryRunner[obj, hook_method]
    end
  end

  ransacker :callbacks do
    Arel.sql("callbacks::text")
  end

  ransacker :custom_attributes do
    Arel.sql("custom_attributes::text")
  end

  def self.ransackable_attributes(_auth_object = nil)
    [:has_callbacks, :has_custom_attributes]
    self.new.attributes.keys
  end

  def self.ransackable_associations(_auth_object = nil)
    @ransackable_associations ||= reflect_on_all_associations.map { |a| a.name.to_s }
  end

  def self.ransackable_scopes(_auth_object = nil)
    [:has_callbacks_in, :has_custom_attributes_in]
  end

  def self.ransackable_scopes_skip_sanitize_args
    [:has_callbacks_in, :has_custom_attributes_in]
  end

  # This is a class level registry of hooks which can be used for validations like this:
  # Merchant.hook_registry.add("hook name" => some_object) some_object should have validate method
  def self.hook_registry
    # ModuleRegistry is infosig-utils class
    @hook_registry ||= ModuleRegistry.new
  end

  def authenticity_token
    super || (@__preset_authenticity_token ||= SecureRandom.uuid)
  end

  def api_secret
    super || (@__preset_api_secret ||= SecureRandom.base64)
  end

end
