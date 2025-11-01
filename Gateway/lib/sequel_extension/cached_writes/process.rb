module SequelExtension::CachedWrites
  class Process
    include Functional
    include Backgroundable
    include Helpers
    sidekiq_options lock: :until_and_while_executing

    PERSISTENCE_OPTIONS = [:strict, :loose]

    # Question: What happens when we have one "bad" record?
    # Expected scenario: Import fails and a DB record is left in Events linking to the wannabe Trx record and no records are processed
    # Plan was: to fetch this bad record via Events and create an API to remove it from the queue
    # What actually happens: The exception breaks the transaction and we can't store the event in the same transaction.
    # Solution: step 1:  store the exception in Events after the transaction breaks
    #
    # persistence:
    #   * strict: if a record fails, the batch is retried
    #   * loose:  if a record fails, the batch is dropped
    #
    # Note on persistence: it is a bad BAD idea to elect for :strict & not set IDs for records, it will duplicate records
    #
    # record_mutator:
    #   * functional class that does a mutation of the record being written - ie, shortening strings before DB write etc
    #
    def call ns, model_klass, options = {}
      options = options.try(:with_indifferent_access) || JSON.parse(options).with_indifferent_access

      status_hash = new_status_hash
      @ns = ns
      batch_size = options.delete(:batch_size) || 1000
      model_class = model_klass.constantize

      persistence = options.delete(:persistence)&.to_sym || :strict # or :loose
      raise ArgumentError.new("persistence must be either :strict or :loose") unless PERSISTENCE_OPTIONS.include?(persistence)

      record_mutator = options.delete(:record_mutator)
      record_mutator = record_mutator.constantize if record_mutator.is_a?(String)

      # binding.pry if $pry && model_class == TransactionSettlement
      unique_attrs = options.delete(:unique_attrs)&.map{|x| x.to_sym}

      begin
        left_elements_to_process = 0
        setup_processing_batch_rv = {}

        REDIS.with do |redis|
          redis.watch(processing_list_key) do
            trace_state redis, "before setup_processing_batch"
            setup_processing_batch_rv = setup_processing_batch(redis, batch_size)
            trace_state redis, "after setup_processing_batch"

            redis_batch = setup_processing_batch_rv[:redis_batch]
            batch = redis_batch_to_normal_batch(redis_batch)
            batch_rv = WriteBatch[model_class, batch, record_mutator: record_mutator, persistence: persistence, unique_attrs: unique_attrs]
            redis.pipelined do |pipeline|
              redis_batch.map{|el| pipeline.lrem(processing_list_key, 1, el)}
            end
            add_batch_rv_to_rv(status_hash, batch_rv)

            trace_state redis, "after write_db_batch"

            left_elements_to_process = redis.llen(master_list_key)
          end
        end
      end while left_elements_to_process.to_i > 0

      status_hash
    ensure
      ::InfoSig.log.info(JSON.generate({class: self.class}.merge(status_hash)))
    end


    private

    def trace_state redis, msg
      # InfoSig.log.debug "SequelExtension::CachedWrites::Process #{@model_class} #{msg}:    master: #{redis.llen(master_list_key)}    processing: #{redis.llen(processing_list_key)}"
    end

    def add_batch_rv_to_rv(sum, x)
      sum[:total] += x[:total]
      sum[:created] += x[:created]
      sum[:updated] += x[:updated]
      sum[:batches] ||= 0
      sum[:batches] += 1
      sum
    end

    def redis_batch_to_normal_batch redis_batch
      redis_batch.reverse_each.map do |redis_el|
        JSON.parse(ActiveSupport::Gzip.decompress(redis_el))
      end
    end

    # makes sure that the processing list has at least @batch_size elements
    def setup_processing_batch(redis, batch_size)
      len = redis.llen(processing_list_key)
      if len < batch_size
        redis.pipelined do |pipeline|
          (batch_size-len).times do
            pipeline.rpoplpush(master_list_key, processing_list_key)
          end
        end
      end

      {
        processing_list_len: redis.llen(processing_list_key),
        redis_batch: redis.lrange(processing_list_key, 0, batch_size-1)
      }
    end

    def processing_list_key
      @processing_list_key ||= CacheKey["CachedWrites/#{@ns}/processing"]
    end

    def master_list_key
      @master_list_key ||= CacheKey["CachedWrites/#{@ns}"]
    end

  end
end
