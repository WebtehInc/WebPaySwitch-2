class MerchantPolicy < ApplicationPolicy

  def index?
    return true if user.super? || user.merchant_scoped?(:index)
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

  def show?
    return true if user.super? || user.merchant_id == record.id
  end

  class Scope < ApplicationPolicy::Scope
  end
end
