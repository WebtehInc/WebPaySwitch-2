class ExchangeRatePolicy < ApplicationPolicy

  def index?
    return true if user.super?
    false
  end

  class Scope < ApplicationPolicy::Scope
  end
end
