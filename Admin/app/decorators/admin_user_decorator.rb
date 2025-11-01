class AdminUserDecorator < ApplicationDecorator
  delegate_all

  def to_s
    model.email
  end
end
