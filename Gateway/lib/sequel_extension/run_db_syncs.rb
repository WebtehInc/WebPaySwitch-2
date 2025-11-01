module SequelExtension
  class RunDbSyncs
    include Functional
    include Backgroundable
    sidekiq_options lock: :until_and_while_executing

    def call
      rv = {}

      begin
        rv[:ping] = PingDatabases.call
      rescue Exception => e
        Event.exception(e)
      end

      rv[:flush_trx_steps] = AuditLog.async_flush_to_db
      rv[:flush_trx_archive_steps] = Transaction.async_flush_to_db
      rv
    end
  end
end
