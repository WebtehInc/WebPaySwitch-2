module SequelExtension::CachedWrites
  module Helpers

    def new_status_hash
      HashWithIndifferentAccess.new(
        total:   0,
        created: 0,
        updated: 0,
        )
    end

    def log_batch_on_error batch, e, model_class, logger, opts_unique_attrs
      logger.error("SequelExtension::CachedWrites::Process||Failed to write whole batch in db||Batch size: #{batch.count}||#{model_class}||")
      batch.each do |el|
        logger.error(SequelExtension::LogRecord[['SequelExtension::CachedWrites::Process', 'Failed to write record in db'], el, type: model_class])
      end
    end

  end
end
