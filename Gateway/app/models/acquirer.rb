class Acquirer < Sequel::Model
  include Resolvable

  delegate :active_links, to: :links

  def self.find_by_logid logid
    Acquirer.where(:logid => logid).first
  end

  def self.create_mock logid, options = {}
    Acquirer::CreateMock[logid, options]
  end

  def gateway_factory ctx = nil, options = {}
    ctx = ClientApi::V10::Context.new unless ctx

    ctx[:acquirer] ||= self

    Gateway::Registry.gateways.resolve(gateway).new(ctx)
  end

  def issuer_logids
    @issuer_logids ||= issuer_logid_csv.to_s.split(/ *, */)
  end

  def get_new_systan options = {}
    max_digits = options.delete(:max_digits) || 6
    if manages_link_uptime
      REDIS.with{ |redis| redis.incr("systans/#{jsecmodule_logid}") % (10 ** max_digits) }
    else
      '%systan%'
    end
  end

  def jsecmodule_logid
    @jsecmodule_logid ||= URI.parse(jsecmodule_urls.first).path.split('/').last
  end

  def jsecmodule_nodes
    @jsecmodule_nodes ||= (jsecmodule_node || 'jsecmodule').split(/, */)
  end

  def jsecmodule_urls
    hostname = ENV['GATEWAY_URL'] || 'https://jsecmodule.herokuapp.com'
    @jsecmodule_urls ||= (jsecmodule_url || build_url_from_hostname(hostname)).split(/, */)
  end

  def links
    @links ||= AcquirerLink.new(self)
  end

  # LEGACY: do not use in new code production code. It's good enough as a shorthand in tests, but
  # you shouldn't depend on this for new important logic
  def settle! business_date, options = {}
    bump_business_date business_date if business_date
    Acquirer::SettleAcquirer[self, options]
  end

  def bump_business_date new_business_date
    update(business_date: new_business_date.strftime("%Y%m%d"))
  end

  def business_date_as_date
    @business_date_as_date ||= Date.parse(business_date)
  end

  private

  def build_url_from_hostname hostname
    return nil unless hostname

    "#{hostname}/#{logid}"
  end

end
