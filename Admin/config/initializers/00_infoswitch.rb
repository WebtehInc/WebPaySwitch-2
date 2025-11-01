module InfoSwitch
  def self.heroku?
    ::Rails.env.production? && ENV['HEROKU_HOST']
  end

  def self.travis?
    ENV['TRAVIS']
  end

  def self.https_enforced?
    ::Rails.env.production? && ENV['HOST_URL'].to_s =~ /^https/
  end

  def self.development_system?
    !::Rails.env.production? || !!ENV['DEVELOPMENT_SYSTEM']
  end

  def self.env
    ::Rails.env
  end

  def self.env? arg
    env.to_s == arg.to_s
  end

  def self.root
    ::Rails.root
  end

  def self.host_url
    @host_url ||= ENV['HOST_URL'] || 'http://localhost:3000'
  end

  def self.host_uri
    @host_uri ||= URI.parse host_url
  end

  def self.get_env env_var, default = nil, options = {}
    if !ENV[env_var.to_s] && (!default || !development_system?)
      if options[:warn]
        warn "can't supply default value for #{env_var}, please set it explicitly"
      else
        raise "can't supply default value for #{env_var}, please set it explicitly"
      end
    elsif ENV[env_var.to_s]
      ENV[env_var.to_s]
    else
      default
    end
  end

  def self.require_files mask
    Dir[mask].sort.each {|file| require file }
  end
end
InfoSig = ::Rails
