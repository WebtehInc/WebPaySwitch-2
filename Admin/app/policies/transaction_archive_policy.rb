class TransactionArchivePolicy < ApplicationPolicy

  def index?
    return true if user.super? || user.acquirer_scoped?(:index) || user.merchant_scoped?(:index)
    false
  end

  class Scope < ApplicationPolicy::Scope
  end
end
