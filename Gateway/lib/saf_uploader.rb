class SafUploader
  include Functional
  include Backgroundable
  include ValidationRaisable
  sidekiq_options lock: :until_and_while_executing

  class SafMustBeApproved < RuntimeError; end

  def call trx_id, gateway_action, options = {}
    t = Transaction[trx_id] || validation_error("Transaction with ID #{trx_id} not found")
    tacq = t.terminal_acquiring_account
    retries = t.saf_history.count if t.saf_history.count > 0

    InfoSwitch.log.info "SafUploader :#{gateway_action} #{t.transaction_type&.upcase&.ljust(8)} (#{t.created_at.strftime("%Y-%m-%d %H:%M:%S")})\t t_id: #{t.id}\t t_PRRN: #{t.reference_number}\t t_ARRN: #{t.acq_reference_number}\t t_amount: #{t.amount} (#{t.currency})\t  #{t.card_data_entry&.upcase}\t retry: #{retries}"

    gw = tacq.gateway_factory
    rv = gw.send(gateway_action, t, {retries: retries}.merge(options))
    raise SafMustBeApproved.new("status is #{rv[:status]}") unless rv[:status] == 'approved'

    rv
  rescue Exception => e
    Event.exception(e, terminal_id: t&.terminal_id, transaction_id: t&.id, merchant_id: t&.merchant_id)

    if t
      rv ||= {}
      saf_history = rv[:saf_history] || {error: 'no-history', created_at: Time.now}
      t.saf_history << saf_history
      t.persist_custom_data!
      t.save_changes
    end

    raise(e)
  end
end
