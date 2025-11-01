class TransactionLogPolicy < ApplicationPolicy

  def index?
    return true if user.super? || user.merchant_scoped?(:index)
    false
  end

  class Scope < ApplicationPolicy::Scope
  end
end
