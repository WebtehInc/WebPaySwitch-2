module SequelExtension::CachedWrites
  class WriteBatch
    extend ClassFunctional
    extend Helpers

    class SkipRecord < RuntimeError; end

    def self.call model_class, batch, options = {}
      rv = new_status_hash
      attrs = primary_key = model = nil

      record_mutator = options.delete(:record_mutator)
      persistence = options.delete(:persistence)
      logger = options.delete(:logger) || InfoSwitch.log
      opts_unique_attrs = options.delete(:unique_attrs)

      begin
        model_class.db.transaction do
          batch.each do |el|
            unless el.is_a?(Hash)
              logger.error("SequelExtension::CachedWrites::Process #{el} is not a hash, skipping")
              next
            end

            attrs = el['a']
            opts  = el['o'] || {}

            unique_attrs = opts['unique_attrs'] || opts_unique_attrs || ['id']

            action = 'updated'

            # here we try to figure out if this is a new object, or something we need
            # to update
            #
            # this usually looks like: {id: 211221}
            # binding.pry if $pry && model_class == TransactionSettlement

            primary_key = unique_attrs.inject(HashWithIndifferentAccess.new){|sum, el| sum[el] = attrs[el.to_s]; sum}
            model = model_class.where(primary_key.symbolize_keys).first

            unless model
              model = model_class.new
              action = 'created'
            end

            InfoSwitch.log.debug("Model: #{model}; primary_key: #{primary_key} attrs: #{attrs}") if attrs.nil?
            model = model_set_attrs!(model, primary_key, attrs)

            begin
              model = record_mutator[model] if record_mutator

              model.save

              logger.debug "SequelExtension::CachedWrites::Process||#{model_class}||#{action}||#{model.values.to_json}||"

              rv[action] += 1
              rv[:total] += 1

            rescue WriteBatch::SkipRecord
              # SkipRecord is raised from the mutator, intention is to... well, skip writing the record
            end
          end

        end

        log_successful_write model_class, batch, logger

      rescue Sequel::DatabaseError => e
        model ||= model_set_attrs!(model_class.new, primary_key, attrs)
        logger.error(SequelExtension::LogRecord[[SequelExtension::CachedWrites::Process, 'Invalid record', "#{e.class}: #{e.message}", primary_key.to_json], attrs, type: model_class])

        Event.exception(e, reference: model)
        raise e if persistence == :strict
        log_batch_on_error batch, e, model_class, logger, opts_unique_attrs

      rescue Exception => e
        raise e if persistence == :strict
        log_batch_on_error batch, e, model_class, logger, opts_unique_attrs
      end

      Event.log_and_go do
        model_class.db.reset_primary_key_sequence(model_class.table_name)
      end

      rv
    end

    private

    def self.model_set_attrs! model, primary_key, attrs, options = {}
      # binding.pry if $pry && model.is_a?(TransactionSettlement)
      attrs ||= {}
      model.strict_param_setting = false
      model.set(attrs)

      primary_key.reject{|k,v| v.nil?}.each do |k, v|
        model.send("#{k}=", v)
      end

      model
    end

    def self.log_successful_write model_class, batch, logger
      batch.each do |el|
        logger.debug("SequelExtension::CachedWrites::ProcessErrors||Succeeded to write record in db||#{el.to_json}||#{model_class.name}||")
      end
    end

  end
end
