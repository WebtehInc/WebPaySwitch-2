class AcquirerPolicy < ApplicationPolicy

  def index?
    return true if user.super? || user.acquirer_scoped?(:index)
    false
  end

  def create?
    return true if user.super?
    false
  end

  def update?
    return true if user.super?
    false
  end

  class Scope < ApplicationPolicy::Scope
  end
end
