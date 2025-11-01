class ApplicationPolicy
  attr_reader :user, :record

  def initialize(user, record)
    @user = user
    @record = record
  end

  def index?
    return true if user.super?
  end

  def set_restricted_params_on_record params
  end

  def show?
    record_visible?
  end

  def create?
    false
  end

  def new?
    create?
  end

  def update?
    false
  end

  def edit?
    update?
  end

  def destroy?
    # return true if user.super?
    false
  end

  def destroy_all?
    destroy?
  end

  def scope
    Pundit.policy_scope!(user, record.class)
  end

  def record_visible?
    return true if user.super?
    scope.where(:id => record.id).exists?
  end

  class Scope
    attr_reader :user, :scope, :klass

    class UnhandledScenario < StandardError; end

    def initialize(user, scope)
      @scope = scope
      @klass = scope.is_a?(Class) ? scope : scope.klass
      @column_names = @klass.column_names
      @user  = user
    end

    def resolve
      return scope.all if user.super? # no filters

      if user.merchant_admin?
        return scope.where(id: user.merchant_id) if klass == Merchant
        return scope.where(merchant_id: user.merchant_id) if has_column? :merchant_id
      elsif user.acquirer_admin?
        return scope.where(id: user.acquirer_id) if klass == Acquirer
        return scope.where(acquirer_id: user.acquirer_id) if has_column? :acquirer_id
      else
        raise UnhandledScenario, "can not resolve this data into a scope, should the user #{user.email} be here?"
      end

      return scope.none
    end

    private

    def has_column? column_name
      @column_names.include? column_name.to_s
    end

  end

end
