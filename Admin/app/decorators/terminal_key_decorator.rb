class TerminalKeyDecorator < ApplicationDecorator
  delegate_all

  def to_s
    rv = []

    rv << (kind || 'N/A').upcase
    rv << "of #{terminal&.decorate&.to_s}"

    rv.join(' ').html_safe
  end

end
