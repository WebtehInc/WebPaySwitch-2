class ActiveAdmin::PagePolicy

  attr_reader :user, :record

  def initialize(user, record)
    @user = user
    @record = record
  end

  def show?
    case record.name
      when 'Dashboard', 'Administration'
        true
      else
        @user.super?
    end
  end

end
