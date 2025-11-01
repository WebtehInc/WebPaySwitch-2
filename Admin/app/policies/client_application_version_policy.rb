class ClientApplicationVersionPolicy < ApplicationPolicy

  def index?
    return true if user.super?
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

  def version_bump?
    return true if user.super?
    false
  end

  class Scope < ApplicationPolicy::Scope
  end
end
