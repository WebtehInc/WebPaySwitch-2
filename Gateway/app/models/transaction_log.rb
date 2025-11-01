class TransactionLog < Sequel::Model

  plugin :serialization, :json, :log


  def self.record attributes
    SequelExtension::CachedWrites::Enqueue["TransactionLog::Record", attributes]
  end

  def self.flush_to_db!
    SequelExtension::CachedWrites::Process["TransactionLog::Record", self.to_s]
  end

  def self.async_flush_to_db
    SequelExtension::CachedWrites::Process.perform_async("TransactionLog::Record", self.to_s)
  end

end
