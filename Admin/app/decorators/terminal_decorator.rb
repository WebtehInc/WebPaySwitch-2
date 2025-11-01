class TerminalDecorator < ApplicationDecorator
  delegate_all

  delegate :name, to: :merchant,
    prefix: true, allow_nil: true

  def to_s
    rv = []

    rv << name
    rv << "T:" + tid if tid
    rv << "M:" + mid if mid

    rv.join(' ').html_safe
  end

  def owner_links
    rv = []

    rv << "M: " + h.link_to(merchant_name.to_s, [:admin, merchant]) if merchant
    rv << "DEBUG" if debug

    rv.join("</BR>").html_safe
  end

  def identification
    rv = []

    rv << "Name: #{name}"
    rv << "TID: #{tid}" if tid
    rv << "MID: #{mid}" if mid

    rv.join("</BR>").html_safe
  end

  def routing
    rv = []

    rv << "#{load_balancer} (#{default_acquirer_logid})</BR>"

    rv << "<UL>"
    terminal_acquiring_accounts.each do |tacq|
      rv << "<LI>#{tacq.acquirer_logid}: " + h.link_to(tacq.tid.to_s + " " + tacq.mid.to_s, [:admin, tacq]) + "</LI>" if tacq.active?
    end
    rv << "</UL>"

    rv.join.html_safe
  end

  def health
    rv = []

    rv << "STATUS: #{status}"
    rv << "Configured at: #{last_configure_terminal_at || 'NEVER'}"
    rv << "Settled at: #{last_settlement_at || 'NEVER'}"
    rv << "Param version: #{parameter_version_terminal.to_i} - #{parameter_version_host}"
    rv << "Batch ID: #{batch_id}"

    rv.join("</BR>").html_safe
  end

  def audit
    rv = []

    rv << "Created: #{created_at}"
    rv << "Updated: #{updated_at}"

    rv.join("</BR>").html_safe
  end

end
