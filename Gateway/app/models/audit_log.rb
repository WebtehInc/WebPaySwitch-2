class AuditLog < Sequel::Model(:versions)

  plugin :serialization, :json, :object
  plugin :serialization, :json, :object_changes


  def self.record obj, options = {}
    audit_log_values = AuditLog::BuildRecord[obj, options]

    yield if block_given?

    if audit_log_values
      SequelExtension::CachedWrites::Enqueue["AuditLog::Record", audit_log_values]
    end
  end

  def self.save_changes_and_log obj, options = {}
    record(obj, options) do
      obj.save_changes
    end
  end

  def self.flush_to_db!
    SequelExtension::CachedWrites::Process["AuditLog::Record", self.to_s]
  end

  def self.async_flush_to_db
    SequelExtension::CachedWrites::Process.perform_async("AuditLog::Record", self.to_s)
  end

end
