class AcquirerSettlementPolicy < ApplicationPolicy

  def index?
    return true if user.super? || user.acquirer_scoped?(record.acquirer_id)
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
