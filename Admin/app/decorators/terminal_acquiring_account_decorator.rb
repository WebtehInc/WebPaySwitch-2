class TerminalAcquiringAccountDecorator < ApplicationDecorator
  delegate_all

  def to_s
    rv = []

    rv << model.terminal.try(:decorate).to_s
    rv << model.acquirer.try(:decorate).to_s

    rv.join(' ').html_safe
  end

  def identification
    rv = []

    rv << "LOGID: " + model.logid.to_s
    rv << "M: "  + h.link_to(model.merchant.try(:decorate).to_s, [:admin, merchant]) if merchant
    rv << "T: "  + h.link_to(model.terminal.try(:decorate).to_s, [:admin, terminal]) if terminal
    rv << "A: "  + h.link_to(model.acquirer.try(:decorate).to_s, [:admin, acquirer]) if acquirer

    rv.join("</BR>").html_safe
  end

  def shop_info
    rv = []

    rv << name
    rv << address
    rv << "#{postal_code} #{city}"
    rv << country
    rv << "MCC: #{mcc}"

    rv.join("</BR>").html_safe
  end

  def health
    rv = []

    rv << "STATUS: #{status}"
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
