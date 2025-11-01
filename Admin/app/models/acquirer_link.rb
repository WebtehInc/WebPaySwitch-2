class AcquirerLink < Struct.new(:acquirer)

  class NoActiveLinks < RuntimeError; end

  delegate :jsecmodule_nodes, :jsecmodule_urls, :jsecmodule_logid,
    to: :acquirer


  def links
    @links ||= jsecmodule_urls.each_with_index.map do |url, idx|
      {
        node: jsecmodule_nodes[idx],
        logid: jsecmodule_logid,
        :url => url
      }
    end
  end

  def active_links
    @active_links ||= links.map do |link|
      link if link_active?(link)
    end.
      compact
  end

  def active?
    active_links.count > 0
  end

  def get_url
    raise NoActiveLinks.new(acquirer.logid) unless active_links.count > 0
    idx = rand(active_links.count)

    active_links[idx][:url]
  end

  def get_host
    get_url.split("/")[0...-1].join("/")
  end

  def get_crypto_host
    get_host
  end

  private

  def link_active? link
    return false if link[:url].end_with?('/inactive')
    return true if (not acquirer.manages_link_uptime) || Rails.env.test?

    REDIS.with do |redis|
      redis.get("#{link[:node]}/link_statuses/#{link[:logid]}")
    end
  end

end
