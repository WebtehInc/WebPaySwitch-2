module ClientApi::V10

  TIMEOUT = 0

  RESP_CODE_TECHNICAL_ERROR  = "5000"
  RESP_CODE_VALIDATION_ERROR = "5001"

  class GatewayError < RuntimeError; end
  class IllegalDecline < RuntimeError; end
  class TestException < Event::Warning; end
  class SettlementMismatch < Event::Warning; end

  class Base
    include Functional

    # drkaround instead "include ValidationError" because validation_error means something else
    # here now
    class ValidationError < ValidationRaisable::ValidationError; end

    # Common API fields
    class Request < Dry::Struct
      transform_keys(&:to_sym)

      attribute? :application_version, Types::Strict::String
      attribute? :authenticity_token,  Types::Strict::String
      attribute? :random,   Types::Strict::String
      attribute? :language, Types::String.default("en".freeze)

      attribute? :custom, Types::String.optional
      attribute? :notify_url, Types::String.optional
    end

    # Common attributes
    attr_accessor :ctx

    # TODO: extract some?
    delegate :request, :response,
      :acq_request,    :acq_response,
      :trx,
      :template_transaction, :nested_ctxs,
      :success?, :fail?, :success!, :fail!,
      :merchant, :terminal, :tacq, :crypto, :client_application_version, :transaction_type, :systan, :client_created_at, :created_at,
      :locally_originated, :merchant_route, :validation_error, :validation_error!, :wrap_validation_raisable,
      :log_and_go, :exception_attributes,
      to: :ctx

    # Common delegators
    # TODO: extract some?
    delegate :id, :secret, :transactions_dataset, :batch_id,
      to: :terminal, prefix: true, allow_nil: true
    delegate :id, :acquirer_id, :tid, :mid, :batch_id, :logid,
      to: :tacq, prefix: true, allow_nil: true
    delegate :id,
      to: :trx, prefix: true, allow_nil: true

    delegate :store_transaction, to: :transaction_store

    def self.test *args
      call(mock_object(*args))
    end

    def call raw_request, options = {}
      init_ctx raw_request, options
      prepare

      if validation_error
        on_error
        log_validation_error
      else
        begin
          Timeout.timeout(TIMEOUT) do
            raise ClientApi::V10::TestException.new("Wiiiiii ;-)") if $TEST_COMMIT_BLOCK_EXCEPTION == :before_commit
            commit
            raise ClientApi::V10::TestException.new("Wiiiiii ;-)") if $TEST_COMMIT_BLOCK_EXCEPTION == :after_commit
          end
        rescue Exception => e
          rollback e if ctx.api_call_sent
          raise e
        end
      end

      ctx.run_futures!
      return ctx
    rescue Exception => e
      log_and_go{ Event::RERAISE_NOT_ASSERTIONS[e] }

      on_error e
      return ctx
    ensure
      ctx.run_futures!(dont_raise: true)
      on_ensure
      log_and_go do
        InfoSwitch.log.debug ctx.to_log_json
      end
    end

    # TODO: implement in child class
    def self.mock_object attrs = {}
      throw "not implemented"
    end

    def init_ctx raw_request, options
      self.ctx = ClientApi::V10::Context.new
      ctx[:trx_started_at] = Time.now
      ctx[:locally_originated] = options.delete(:locally_originated)
      ctx[:merchant_route] = options.delete(:merchant_route)

      ctx.action = self.class.to_s.underscore.dasherize
      ctx.request  = self.class::Request.new(raw_request).to_h

      if raw_request.has_key?(:terminal)
        ctx.terminal = raw_request[:terminal]
        ctx.request[:terminal] = ctx.terminal
      else
        wrap_validation_raisable do
          if raw_request.has_key?(:merchant) && ctx[:merchant_route]
            ApiHelper::TerminalFromAuthenticityToken[ctx, raw_request[:merchant].authenticity_token,
              merchant_route: true]
          else
            ApiHelper::TerminalFromAuthenticityToken[ctx, request[:authenticity_token],
              locally_originated: ctx[:locally_originated]]
          end
          # SetTerminalCavFromRequest did it's work within ApiHelper::TerminalFromAuthenticityToken
          ctx.client_application_version = terminal&.client_application_version
        end
      end

      ctx.request[:input_method] = 'keyed' unless raw_request[:input_method].present?

      ctx.merchant = terminal.try(:merchant)
      ctx.created_at = Time.now

      ctx.options = options

      ctx[:merchant_id]  = ctx.merchant.try(:id)
      ctx[:terminal_id]  = ctx.terminal.try(:id)

      if ctx.terminal && ctx.terminal.client_application_version
        wrap_validation_raisable do
          self.ctx = AppCallback::RunAll[ctx, callback: 'after-base-init']
        end
      end
    end

    # TODO: implement in child class
    def prepare
      validate_terminal!
      setup_terminal_application_version!
      validate_tacq! if ctx.should_have_tacq && !should_have_template_transaction?
      raise ClientApi::V10::TestException.new("Wiiiiii ;-)") if $TEST_COMMIT_BLOCK_EXCEPTION == :prepare
    end

    # TODO: implement in child class
    def commit
      if transaction_workflow?
        Terminal::SettleTerminal.handle_trx_counters(terminal)
      end
    end

    # TODO: implement in child class
    def rollback e
    end

    # TODO: implement in child class
    def on_error e = nil
      ctx.response = {
        error: error_message(e)
      }
    end

    def on_ensure
      self.ctx = AppCallback::RunAll[ctx, callback: 'ensure']
      if self.ctx.trx
        ctx.trx.redis_archive_push
      end
    end

    protected

    def acquirer_logid
      ctx.acquirer&.logid
    end

    def should_have_template_transaction?
      @should_have_template_transaction
    end

    def calculate_template_transaction
      nil
    end

    def transaction_store
      ClientApi::V10::TransactionStore.new(ctx)
    end

    def transaction_workflow?
      self.class.included_modules.include?(ClientApi::V10::TransactionHelpers)
    end

    def error_response_code e
      if e
        if e.is_a?(ValidationRaisable::ValidationError)
          validation_error
        else
          ResponseCode::RC_TECHNICAL_ERROR.with(append: "#{e.class}: #{CGI::escapeHTML(e.message)}")
        end
      elsif validation_error
        validation_error
      else
        InfoSwitch.log.error "unknown error! e: #{e.inspect} validation_error: #{validation_error}"
        "unknown error!"
      end
    end

    def error_message e
      error_response_code(e).response_message
    end

    def error_code e
      error_response_code(e).response_code
    end


    private

    def validate_terminal!
      validation_error!(ResponseCode::RC_UNKNOWN_TERMINAL) unless terminal
    end

    def setup_terminal_application_version!
      return unless terminal
      return if ctx.client_application_version

      wrap_validation_raisable do
        ctx.client_application_version = ApiHelper::SetTerminalCavFromRequest[ctx]
      end
    end

    # TODO: extract?
    def validate_tacq!
      validation_error!(ResponseCode::RC_NO_ACTIVE_TACQS) unless tacq
    end

    def log_validation_error
      log_and_go(severity: 'warn') do
        raise ValidationError.new(validation_error.msg)
      end
    rescue Exception => e2
      InfoSwitch.log.error e2
    end

  end

end
