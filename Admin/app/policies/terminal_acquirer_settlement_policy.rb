class TerminalAcquirerSettlementPolicy < ApplicationPolicy

  def index?
    return true if user.super? || user.acquirer_scoped?(:index) || user.merchant_scoped?(:index)
    false
  end

  def create?
    false
  end

  def update?
    false
  end

  class Scope < ApplicationPolicy::Scope
  end
end
