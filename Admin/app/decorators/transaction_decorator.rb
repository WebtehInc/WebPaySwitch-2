class TransactionDecorator < ApplicationDecorator
  delegate_all

  delegate :merchant, :terminal, :terminal_acquiring_account, :acquirer,
    to: :object

  delegate :name,
    to: :merchant, prefix: true, allow_nil: true

  delegate :name,
    to: :terminal, prefix: true, allow_nil: true

  delegate :tid, :mid,
    to: :terminal_acquiring_account, prefix: :tacq, allow_nil: true

  delegate :name,
    to: :acquirer, prefix: true, allow_nil: true

  alias_method :t, :object
  alias_method :tacq, :terminal_acquiring_account


  def owner_links
    rv = []

    rv << ("M: "  + link_to_merchant(merchant)) if merchant
    rv << ("T: "  + link_to_terminal(terminal)) if terminal
    rv << ("TA: " + link_to_tacq(tacq)) if tacq
    rv << ("A: "  + link_to_acquirer(acquirer)) if acquirer

    rv.
      join("<br/>").
      html_safe
  end

  def trx
    rv = []

    rv << t.transaction_type.to_s.upcase
    rv << 'OFFLINE' if t.offline
    rv << "VOICEREF: #{t.custom_attributes['voice_referral_rrn']}" if t.custom_attributes['voice_referral_rrn']
    rv << t.custom_attributes['reversal_reason'] if t.transaction_type.to_s =~ /reversal/
    if t.custom_attributes['saf_history']
      rv << "REPEATS: #{t.custom_attributes['saf_history'].count + 1}"
      rv << " from #{t.created_at}"
      rv << " to #{t.updated_at}"
    else
      rv << t.created_at
    end
    rv << ''
    rv << t.direction.to_s.upcase

    rv.
      join("<br/>").
      html_safe
  end

  def references
    rv = [
      "SYS: #{t.systan}",
      "PRRN: #{t.reference_number}",
      "ARRN: #{t.acq_reference_number}",
      "AUTH: #{t.approval_code}",
      "BATCHID: #{t.batch_id}"
    ]

    rv.
      join("<br/>").
      html_safe
  end

  def statuses
    rv = [
      "STATUS: #{t.status}",
      "MSG: #{response_message_with_linebreak}",
      "CODE: #{t.response_code}",
      "ACQ CODE: #{t.acq_response_code}"
    ]

    if t.direction == 'response' && t.status != 'approved' && t.transaction_type != 'dcc'
      rv << "#{acq_response_message_with_linebreak}"
    end

    rv.
      join("<br/>").
      html_safe
  end

  def cardholder
    if t.masked_pan.present?
      cc_pan_info = t.masked_pan.to_s + " (#{t.expiration_date})"
      cc_auth_ctx = t.custom_attributes['card_data_entry'].to_s.upcase + ", " + t.custom_attributes['cardholder_authentication'].to_s
    end

    # used in non-card transactions such as direct-payment
    if t.cc_brand.present?
      brand_and_issuer = t.cc_brand.to_s.upcase + " (" + t.cc_issuer.to_s + ")"
    end

    rv = [
      cc_pan_info,
      brand_and_issuer,
      cc_auth_ctx
    ].
      compact

    rv.
      join("<br/>").
      html_safe
  end

  def amounts
    rv = [
      "TRX: "  + h.humanized_money_with_symbol(t.amount_money),
      "BILL: " + h.humanized_money_with_symbol(t.acq_amount_money)
    ]

    if t.dcc_performed
      rv += [
        "EX: " + t.currency_exchange_rate.to_f.round(6).to_s
      ]
    end


    if t.installments.to_i > 1
      rv += [
        'INST: ' + t.installments.to_s
      ]
    end

    rv.
      join("<br/>").
      html_safe
  end

  def hashed_pan_code
    t.hashed_pan.to_s.slice(0, 5)
  end

  def custom_attributes_data
    t.custom_attributes_data&.reject { |k, v| k.to_s.include? 'encrypted' }
  end

  private

  def response_message_with_linebreak
    rv = CGI::escapeHTML(t.response_message.to_s)
    return rv if rv.to_s.length <= 22

    h.content_tag :div, class: 'response-message-with-linebreaks' do
      rv.split(/(.{22})/).
        reject{|s| s.empty?}.
        map{|s| CGI::escapeHTML(s)}.
        map{|s| h.content_tag(:span, s)}.
        join.html_safe
    end
  end

  def acq_response_message_with_linebreak
    rv = t.acq_response_message
    return rv if rv.to_s.length <= 22

    h.content_tag :div, class: 'response-message-with-linebreaks' do
      rv.split(/(.{22})/).
        reject{|s| s.empty?}.
        map{|s| CGI::escapeHTML(s)}.
        map{|s| h.content_tag(:span, s)}.
        join.html_safe
    end
  end

end
