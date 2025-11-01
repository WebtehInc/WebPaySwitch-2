class TerminalAcquiringAccountPolicy < ApplicationPolicy

  def index?
    return true if user.super? || user.acquirer_scoped?(:index) || user.merchant_scoped?(:index)
    false
  end

  def create?
    return true if user.super? || user.merchant_scoped?(:create)
  end

  def update?
    return true if user.super? || user.merchant_scoped?(record.merchant_id)
  end

  def set_restricted_params_on_record params
    return true if record.persisted?

    terminal = Terminal.new.policy_for(user).scope.where(id: params['terminal_id']).first
    raise "restricted terminal with id #{params['terminal_id']}" unless terminal

    if params['acquirer_logid'].present?
      acquirer = user.acquirer || Acquirer.find_by_logid(params['acquirer_logid'])
      raise "restricted acquirer with logid #{params['acquirer_logid']} id #{params['acquirer_id']}" unless acquirer
    end

    record.merchant_id = user.merchant_id || (params['merchant_id'].present? ? params['merchant_id'] : nil) || terminal.merchant_id
    record.acquirer_id = acquirer.try(:id)
    record.terminal_id = terminal.id
  end

  class Scope < ApplicationPolicy::Scope
  end
end
