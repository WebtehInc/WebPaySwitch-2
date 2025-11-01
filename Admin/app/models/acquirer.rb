class Acquirer < ActiveRecord::Base

  has_paper_trail meta: { :acquirer_id => lambda{ |record| record.id } }
  has_many :audit_logs, as: :versionable,
    foreign_key: :item_id, foreign_type: :item_type


  has_many :terminal_acquiring_accounts
  has_many :terminals, through: :terminal_acquiring_accounts
  has_many :transactions
  has_many :acquirer_settlements

  validates :logid, :name,
    # :jsecmodule_url, :jsecmodule_node,
    presence: true


  delegate :active_links, to: :links

  def jsecmodule_logid
    @jsecmodule_logid ||= URI.parse(jsecmodule_urls.first).path.split('/').last
  end

  def jsecmodule_nodes
    @jsecmodule_nodes ||= (jsecmodule_node || 'jsecmodule').split(/, */)
  end

  def jsecmodule_urls
    @jsecmodule_urls ||= (jsecmodule_url || build_url_from_hostname(ENV['GATEWAY_URL']) || build_url_from_hostname('https://jsecmodule.herokuapp.com')).split(/, */)
  end

  def links
    @links ||= AcquirerLink.new(self)
  end

  def self.ransackable_attributes(_auth_object = nil)
    self.new.attributes.keys
  end

  def self.ransackable_associations(_auth_object = nil)
    @ransackable_associations ||= reflect_on_all_associations.map { |a| a.name.to_s }
  end

  private

  def build_url_from_hostname hostname
    return nil unless hostname

    "#{hostname}/#{logid}"
  end

end
