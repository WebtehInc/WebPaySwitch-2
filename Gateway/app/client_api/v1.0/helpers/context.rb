module ClientApi::V10
  class Context < HashContainer
    # drkaround instead "include ValidationError" because validation_error means something else
    # here now
    class ValidationError < ValidationRaisable::ValidationError; end

    # ==================== BEGIN: non-volatiles =======================
    # Client request-response context
    attribute :terminal

    attribute :request,  default: ->{ {} }
    attribute :response, default: ->{ {} }

    # Persisted trx data context
    attribute :trx

    # Acquirer request-response context
    attribute :acq_request,  default: ->{ Gateway::Helpers::AcqRequest.new }
    attribute :acq_response, default: ->{ Gateway::Helpers::AcqResponse.new }

    # ISO host request-response context
    attribute :iso_exchanges, default: ->{ [] }

    # Other context
    attribute :action
    attribute :status
    attribute :transaction_type # overriden below
    attribute :env,      default: ->{ {} }
    attribute :options,  default: ->{ {} }
    attribute :nested_ctxs, default: ->{ {} }

    attribute :should_have_tacq

    # TODO:
    attribute :errors,   default: ->{ [] }
    attribute :messages, default: ->{ [] }
    # ==================== END:   non-volatiles =======================


    # ==============  BEGIN: volatiles & their delegates ==============
    attribute :merchant
    attribute :client_application_version
    attribute :tacq
    attribute :acquirer
    attribute :template_transaction
    attribute :created_at

    attr_accessor :gw, :dcc_gw, :load_balancer, :installment_options
    # ==============  END:   volatiles & their delegates ==============


    # ====================== BEGIN: left-right ========================
    def success?
      status == 'success'
    end

    def success!
      self.status = 'success'
    end

    def fail?
      status == 'fail'
    end

    def fail!
      self.status = 'fail'
    end
    # ====================== END:   left-right ========================

    delegate :brand, to: :cc_helper, prefix: :cc

    def transaction_type;   self[:transaction_type] || request[:transaction_type] end
    def systan;             request[:systan];           end
    def client_created_at;  request[:created_at];       end

    def locally_originated; self[:locally_originated];   end
    def validation_error;   self[:validation_error];     end # TODO: name clash here with ValidationRaisable

    def template_transaction_id; self[:template_transaction_id]; end

    def api_call_sent; self[:api_call_sent]; end

    def pci_dss_filters; self[:pci_dss_filters] ||= []; end

    def wrap_validation_raisable(options = {})
      yield
    rescue ValidationRaisable::ValidationError => e
      rc = options.delete(:rc) || ResponseCode::RC_VALIDATION_ERROR
      message = options.delete(:message) || e.message
      validation_error!(rc, append: message)
    end

    def validation_error! message, options = {}
      self[:validation_error] ||= message.is_a?(ResponseCode) ? message.with(options) : ResponseCode.msg(message).with(options)
    end

    def raise_validation_error! message, options = {}
      self[:validation_error] = message.is_a?(ResponseCode) ? message.with(options) : ResponseCode.msg(message).with(options)
      raise ValidationError.new(self[:validation_error].response_message)
    end

    def add_pci_dss_filter &block
      pci_dss_filters << block
    end

    def futures
      @futures ||= []
    end

    def run_futures! options = {}
      dont_raise = options[:dont_raise]
      rv = futures.each{|f| log_and_go{ dont_raise ? f.value : f.value! } }
      @futures = []
      rv
    end

    def masked_request
      return '' unless request

      @masked_request = begin
        rv = request.clone
        t  = trx || Transaction.new
        rv[:pan] = t.masked_pan  if rv[:pan]
        rv[:track2] = "masked"   if rv[:track2]   # TODO
        rv[:emv_data] = "masked" if rv[:emv_data] # TODO
        rv[:pin_block] = "masked" if rv[:pin_block] # TODO

        # TODO: this shit doesn't work in a spectacular way:
        #
        # if InfoSwitch.pci_dss?
        #   pci_dss_filters.each do |filter|
        #     log_and_go do
        #       rv = filter.call(rv)
        #     end
        #   end
        # end

        rv
      end
    end

    def cc_helper
      @cc_helper ||= CreditCard.new(clear_pan)
    end

    def clear_pan
      request[:pan] || (trx.try(:decrypted_sensitive_data) || {})[:pan]
    end

    def crypto
      @crypto ||= Gateway::Crypto.new
    end

    def order_history
      trx.try(:history)
    end

    def direct_payment?
      transaction_type == 'direct_payment'
    end

    def log_and_go(options = {})
      rv = Event.log_and_go do
        Event.log_and_go(exception_attributes.merge(options)) do
          yield
        end
      end

      if rv.is_a?(Event) && !rv.transaction_id
        unassigned_event_ids << rv.id
      end

      rv
    end

    def unassigned_event_ids
      @unassigned_event_ids ||= []
    end

    def exception_attributes
      {
        merchant_id: merchant&.id,
        terminal_id: terminal&.id,
        transaction_id: trx&.id,
        request: masked_request,
      }
    end

    def assign_unassigned_events!
      trx_id = trx&.id
      return nil unless trx_id
      return nil if unassigned_event_ids.empty?

      Event.where(id: unassigned_event_ids).update(transaction_id: trx_id)
      @unassigned_event_ids = []
    end

    def to_log_json
      # rubocop:disable Layout/HashAlignment
      rv = JSON.pretty_generate({
        action:        action,
        env:           env,
        pos_request:   ( request || {} ).compact,
        iso_exchanges: iso_exchanges,
        pos_response:  response
      }.dup_and_deblankify)
      # rubocop:enable Layout/HashAlignment

      if InfoSwitch.pci_dss?
        pci_dss_filters.each do |filter|
          log_and_go do
            rv = filter.call(rv)
          end
        end
      end

      rv
    end

    def filter_track2 track2
      return if track2.to_s.length < 20

      filter = lambda do |s|
        track2 = track2.dup # WTF!?
        pan = track2.split('=')[0]
        service_code = track2.split('=')[1].to_s[4..6]
        masked_track2 = track2.dup

        masked_track2.gsub!(pan, pan[0...6] + "*******" + pan[-4..-1]) if pan.to_s.length > 10
        masked_track2.gsub!(service_code, '***')

        s.gsub(track2, masked_track2)
      end

      # hack
      self[:pci_dss_filters] = [filter] + pci_dss_filters
    end

    def filter_pan pan
      return if pan.to_s.length < 10

      add_pci_dss_filter do |s|
        pan = pan.dup # WTF!?
        masked_pan = pan[0...6] + "*******" + pan[-4..-1]
        s.gsub(pan, masked_pan)
      end
    end

    def filter_other string
      return unless string

      add_pci_dss_filter do |s|
        string = string.dup # WTF!?
        s.gsub(string, '*' * string.length)
      end
    end

    def merchant_route; self[:merchant_route]; end



    private




  end

end
