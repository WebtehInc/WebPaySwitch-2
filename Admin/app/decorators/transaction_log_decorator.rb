class TransactionLogDecorator < ApplicationDecorator
  delegate_all

  delegate :merchant, :terminal, :trx,
    to: :object

  delegate :name,
    to: :merchant, prefix: true, allow_nil: true

  delegate :name,
    to: :terminal, prefix: true, allow_nil: true

  alias_method :t_log, :object


  def owner_links
    rv = []

    rv << "TRX: " + link_to_transaction(object.trx) if object.trx
    rv << "M: "  + link_to_merchant(merchant) if merchant
    rv << "T: "  + link_to_terminal(terminal) if terminal

    rv.
      join("<br/>").
      html_safe
  end

  def trx_
    rv = []

    rv << t_log.transaction_type.to_s.upcase
    rv << 'OFFLINE' if t_log.offline
    rv << "POS:  #{t_log.pos_time}"
    rv << "HOST: #{t_log.created_at}"
    rv << ''

    rv.
      join("<br/>").
      html_safe
  end

  def references
    rv = [
      "SYS: #{t_log.systan}",
      "BATCHID: #{t_log.batch_id}"
    ]

    rv.
      join("<br/>").
      html_safe
  end

  def statuses
    rv = [
      "STATUS: #{t_log.status}",
      "MSG: #{response_message_with_linebreak}",
    ]

    rv.
      join("<br/>").
      html_safe
  end

  def cardholder
    rv = [
      t_log.masked_pan.to_s,
    ]

    rv.
      join("<br/>").
      html_safe
  end

  def log
    "<PRE>#{CGI::escapeHTML(JSON.pretty_generate(object.log))}</PRE>".html_safe
  end

  def amounts
    rv = [
      "TRX: " + h.humanized_money_with_symbol(t_log.amount_money),
    ]

    rv.
      join("<br/>").
      html_safe
  end


  private

  def response_message_with_linebreak
    rv = CGI::escapeHTML(t_log.response_message.to_s)
    return rv if rv.to_s.length <= 22

    h.content_tag :div, class: 'response-message-with-linebreaks' do
      rv.split(/(.{22})/).
        select{|s| s.length > 0}.
        map{|s| CGI::escapeHTML(s)}.
        map{|s| h.content_tag(:span, s)}.
        join.html_safe
    end
  end

end
