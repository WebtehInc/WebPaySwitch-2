module Gateway
  class BatchUploadRunner
    include Functional
    include Backgroundable
    sidekiq_options lock: :until_and_while_executing

    class DeclinedBatch < RuntimeError; end

    def self.close_batch tacq_s, options = {}
      close_now = false
      if InfoSwitch.env == :test && !options[:close_async]
        close_now = true
      end
      tacq = tacq_s.terminal_acquiring_account
      initial_tacq_state = tacq.status
      gateway = tacq.gateway_factory

      unless gateway.respond_to?(:batch_upload)
        return nil
      end
      Gateway::BatchUploadRunner.set_states tacq_s, 'in-progress', tacq, 'settling'

      if close_now
        call(tacq_s.id, initial_tacq_state: initial_tacq_state)
      else
        perform_async(tacq_s.id, initial_tacq_state: initial_tacq_state)
      end
    end

    def call tacq_s_id, options = {}
      options = options.with_indifferent_access
      tacq_s = TerminalAcquirerSettlement[tacq_s_id] || raise(ArgumentError.new("could not find terminal acquirer settlement for id"))
      tacq = tacq_s.terminal_acquiring_account
      gateway = tacq.gateway_factory
      ctx = gateway.ctx
      initial_tacq_state = options[:initial_tacq_state]

      # magic here:
      Gateway::BatchUploadRunner.set_states tacq_s, 'in-progress', tacq, 'settling'
      rv = gateway.batch_upload(tacq_s)
      unless rv[:status] == 'approved'
        raise DeclinedBatch.new('batch has been declined')
      end

      # YAAAY!
      Gateway::BatchUploadRunner.set_states tacq_s, 'approved', tacq, initial_tacq_state

    rescue Exception => e
      # An error :-(
      tacq_s_state = e.is_a?(DeclinedBatch) ? 'declined' : 'error'
      Gateway::BatchUploadRunner.set_states tacq_s, tacq_s_state, tacq, 'disabled'
      ctx.log_and_go{raise e} # log it before raising it
      raise(e)
    end

    def self.set_states tacq_s, tacq_s_state, tacq, tacq_state
      DB.transaction do
        tacq_s.update(status: tacq_s_state) if tacq_s_state
        tacq.update(status: tacq_state) if tacq_state
      end
    end

  end
end
