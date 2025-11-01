class AdminUserPolicy < ApplicationPolicy

  def index?
    return true if user.super? || user.acquirer_scoped?(:index) || user.merchant_scoped?(:index)
    false
  end

  def create?
    return true if user.super? || user.acquirer_scoped?(:create) || user.merchant_scoped?(:create)
    false
  end

  def update?
    return true if user.super? || user.acquirer_scoped?(record.acquirer_id) || user.merchant_scoped?(record.merchant_id)
    false
  end

  def set_restricted_params_on_record params
    record.merchant_id = user.merchant_id || params['merchant_id']
    record.acquirer_id = user.acquirer_id || params['acquirer_id']

    if user.role == 'super'
      record.role = params['role']
    else
      record.role = user.role
    end
  end

  class Scope < ApplicationPolicy::Scope
  end
end
