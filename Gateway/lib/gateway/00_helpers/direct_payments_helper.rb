module Gateway
  module DirectPaymentsHelper

    def update_ctx_with_transaction_from_acquirer! acq_trx_id, options = {}
      t_id = DirectPayment::TrxCache.fetch("#{ctx[:acquirer].logid}/#{acq_trx_id}") || hack_validation_error('Invalid acquirer transaction id')

      ctx[:trx] = trx = Transaction[t_id] || raise('Transaction not found')
      ctx[:acquirer] = trx.acquirer
      ctx[:terminal] = trx.terminal
      ctx[:merchant] = trx.merchant
      ctx[:tacq] = trx.terminal_acquiring_account
      ctx[:trx]  = ctx[:trx]

      ctx
    end

    # https://github.com/info-sig/InfoSwitch/issues/412
    def hack_validation_error msg
      raise ValidationRaisable::ValidationError.new(msg)
    end

    def enable_rollback!
      ctx[:api_call_sent] = true
    end

  end
end
