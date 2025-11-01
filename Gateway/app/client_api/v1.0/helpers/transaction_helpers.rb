module ClientApi::V10
  module TransactionHelpers

    # FIXME: Not used?
    SENSITIVE_DATA = [:pan, :cvv, :pin_block, :pin_block_format, :emv_data, :track1, :track2, :track3]

    # CardAttributes are group of attributes which can then be included in requests. This is a way to make common attributes for many classes.
    module CardAttributes
      # FIXME: Define Concern and explain how they fit in the picture.
      extend ActiveSupport::Concern

      included do
        # Sensitive:
        attribute? :pan, Types::String
        attribute? :cvv, Types::String # if keyed entry and CVV entry allowed
        attribute? :pin_block, Types::String # if online pin trx
        attribute? :dukpt_ksn, Types::String # if online pin trx with dukpt
        attribute? :pin_block_format, Types::String # if online pin trx
        attribute? :emv_data, Types::String # if EMV transaction
        attribute? :track2, Types::String

        attribute? :sensitive_data, Types::String

        # Not sensitive:
        attribute? :expiration_date, Types::String
        attribute? :card_data_entry, Types::String
        attribute? :cardholder_authentication, Types::String
        attribute? :pos_entry_mode, Types::String
      end
    end

    IssuedCard.create(:default,        '4111111111111111=17072011818341800000', pin: '1234') # issued by xml-sim
    IssuedCard.create(:default_off_us, '4222222222222220=17072011818341800000', pin: '1234') # off-us
    IssuedCard.create(:off_us_cless,   '2223000010085147=19122010000000008040', pin: '1234', cless: true)
    IssuedCard.create(:default_amex,   '377504973991009=190420115052431500000', pin: '1234')
    IssuedCard.create(:default_amex_magstripe, '377504973991009=190430115052431500000', pin: '1234', cless: true)
    IssuedCard.create(:default_amex_cless, '374245001761005=200172012065294400028', pin: '1234', cless: true)


    protected

    def direct_payment_api?
      false
    end

    def init_ctx raw_request, options
      super raw_request, options

      # ======= TODO: this code smells, think about it ===========
      ctx.template_transaction = calculate_template_transaction
      ctx[:template_transaction_id] = ctx.template_transaction.try(:id)

      ctx.should_have_tacq = true
      if template_transaction
        ctx.tacq = template_transaction.terminal_acquiring_account
        ctx.acquirer = template_transaction.acquirer
        if template_transaction.gateway
          ctx.gw = template_transaction.gateway_factory ctx
        else
          # Transaction which didn't pass validation don't have gateway
          InfoSwitch.log.warn("Can't setup gateway, because template_transaction.gateway is nil.")
        end
      elsif should_have_template_transaction? && !template_transaction
        # :-( we don't want load balancer code running in this case, it's not the idea
      else
        ctx.installment_options = terminal&.installment_options_factory
        ctx.load_balancer = terminal&.load_balancer_factory
        if request[:tacq_logid].present?
          ctx.tacq = terminal.get_tacq_for_logid(request[:tacq_logid])
        else
          ctx.tacq = ctx.load_balancer&.call(ctx)
        end
        ctx[:load_balancer_class] = ctx.load_balancer&.class.to_s

        ctx.acquirer ||= tacq&.acquirer
        ctx.gw       ||= tacq.try(:gateway_factory, ctx)
      end
      # ======= TODO: this code smells, think about it ===========
      ctx.dcc_gw = tacq.try(:dcc_provider_factory, ctx)

      ctx[:tacq_id]      = ctx.tacq.try(:id)
      ctx[:acquirer_id]  = ctx.acquirer.try(:id)
      ctx[:acquirer_logid] = ctx.acquirer.try(:logid)
      ctx[:gw_class]     = ctx.gw.try(:class).to_s
      ctx[:dcc_gw_class] = ctx.dcc_gw.try(:class).to_s

      # ordering is important here:
      ctx.filter_track2 request[:track2]
      ctx.filter_pan request[:pan]
      ctx.filter_other request[:pin_block]
    end

    def dcc_response_fields
      # rubocop:disable Layout/HashAlignment
      {
        dcc_performed:    !!trx.dcc_performed,
        amount:           trx.amount,
        currency:         trx.currency,
        billing_amount:   trx.acq_amount,
        billing_currency: trx.acq_currency,
        currency_exchange_margin: trx.currency_exchange_margin,
        currency_exchange_rate: trx.currency_exchange_rate,
        currency_exchange_provider: trx.dcc_performed ? 'test-hnb' : nil
      }
      # rubocop:enable Layout/HashAlignment
    end

    def gw_prepare!;  self.ctx = ctx.gw.prepare  if ctx.gw; end
    def gw_commit!;   self.ctx = ctx.gw.commit   if ctx.gw; end
    def gw_rollback!; self.ctx = ctx.gw.rollback if ctx.gw; end

    def installment_errors bin, transaction_type, number_of_installments, trx_amount, trx_currency
      ctx.gw.try(:installment_errors, bin, transaction_type, number_of_installments, trx_amount, trx_currency) ||
        []
    end

    def dcc_gw_prepare!;  self.ctx = ctx.dcc_gw.prepare  if ctx.dcc_gw; end
    def dcc_gw_commit!;   self.ctx = ctx.dcc_gw.commit   if ctx.dcc_gw; end
    def dcc_gw_rollback!; self.ctx = ctx.dcc_gw.rollback if ctx.dcc_gw; end

    def dcc_gw_and_gw_are_same?
      ctx.dcc_gw == ctx.gw
    end

    def pan_validations!
      validation_error!(ResponseCode::RC_VALIDATION_ERROR, append: 'PAN') and return unless request[:pan]
      validation_error!(ResponseCode::RC_VALIDATION_ERROR, append: 'PAN') if !ctx.cc_helper.try(:valid?) unless ENV['ALLOW_INVALID_PANS']
    end

    def reversible_gateway_error?
      ctx.acq_response.response_code == ResponseCode::RC_GATEWAY_ERROR and !(ctx.acq_response.response_message =~ /link is down/)
    end

    def build_installment_options
      # rubocop:disable Layout/HashAlignment
      ctx.installment_options&.call(
        request:   ctx.request,
        tacq:      ctx.tacq,
        terminal:  ctx.terminal
      )
      # rubocop:enable Layout/HashAlignment
    end

    def track2_helper
      @track2_helper ||= Gateway::Helpers::Track2.new(request[:track2])
    end

  end
end
