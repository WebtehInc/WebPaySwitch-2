class TerminalSettlementPolicy < ApplicationPolicy

  def index?
    return true if user.super? || user.merchant_scoped?(:index)
    false
  end

  def mark_resolved?
    return true if user.super? || user.merchant_scoped?(record.merchant_id)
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
