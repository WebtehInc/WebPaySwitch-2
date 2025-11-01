class TerminalPolicy < ApplicationPolicy

  def index?
    return true if user.super? || user.merchant_scoped?(:index) || user.acquirer_scoped?(:index)
    false
  end

  def set_restricted_params_on_record params
    record.merchant_id = user.merchant_id || params['merchant_id']
  end

  def create?
    return true if user.super? || user.merchant_scoped?(:create)
  end

  def update?
    return true if user.super? || user.merchant_scoped?(record.merchant_id)
  end

  def clone?
    create?
  end

  class Scope < ApplicationPolicy::Scope
    def resolve
      if user.super? || user.merchant_scoped?(:index)
        return super
      else
        return scope.none
      end
    end
  end
end
