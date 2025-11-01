class ClientApplicationVersion < Sequel::Model
  include Resolvable

  LIVE_STATUSES = ['active', 'deprecated']

  plugin :serialization, :json, :callbacks
  plugin :serialization, :json, :parameters

  one_to_many :terminals, primary_key: :logid, key: :application_version

  def self.create_mock options = {}
    logid = options.delete(:logid) || '1.0 Blue Penguin'
    callbacks = options.delete(:callbacks) || ['KeyScheme::SessionKeys']

    rv = resolve(logid)

    unless rv
      rv = create(
        logid: logid, name: 'The Blue Penguino, of v1.0',
        client_type: 'classic attended',
        callbacks: callbacks,
        status: 'active'
      )
    end

    rv.update(options)

    rv
  end

  def live?
    LIVE_STATUSES.include?(status)
  end

  # def self.flush_to_db!
  #   SequelExtension::CachedWrites::Process["AuditLog::Record", self.to_s]
  # end
  #
  # def self.async_flush_to_db
  #   SequelExtension::CachedWrites::Process.perform_async("AuditLog::Record", self.to_s)
  # end

end
