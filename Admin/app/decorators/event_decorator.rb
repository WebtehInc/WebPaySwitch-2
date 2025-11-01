class EventDecorator < ApplicationDecorator
  delegate_all

  delegate :merchant, :terminal, :a_transaction,
    to: :object

  delegate :name,
    to: :merchant, prefix: true, allow_nil: true

  delegate :name,
    to: :terminal, prefix: true, allow_nil: true

  # delegate :name,
  #   to: :transaction, prefix: true, allow_nil: true

  alias_method :e, :object
  alias_method :transaction, :a_transaction

  def time_and_place
    rv = []

    rv << e.created_at
    rv << e.worker

    rv.
      join("<br/>").
      html_safe
  end

  def counter
    e.counter
  end

  def backtrace
    return '' unless e.backtrace.is_a?(Array)

    rv = "<PRE>" +
      e.backtrace.join("\n") +
      "</PRE>"

    rv.html_safe
  end

  def error_message
    rv = []

    rv << e.error_class
    rv << CGI::escapeHTML(e.error_message.to_s)

    rv.
      join("<br/>").
      html_safe
  end

  def references
    rv = []

    rv << "M: "  + h.link_to(merchant_name.to_s, [:admin, merchant]) if merchant
    rv << "T: "  + h.link_to(terminal_name.to_s, [:admin, terminal]) if terminal
    rv << "TRX: " + h.link_to(transaction.id.to_s, [:admin, transaction]) if transaction

    rv.
      join("<br/>").
      html_safe
  end


  private

  def referenced_object
    return nil unless e.reference_class && e.reference_id

    e.reference_class.constantize.find(e.reference_id)
  rescue Exception => ex
    "#{ex.class} #{ex.message}"
  end

end
