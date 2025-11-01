class ApplicationController < ActionController::Base
  include Pundit

  # Prevent CSRF attacks by raising an exception.
  # For APIs, you may want to use :null_session instead.

  # after_action :verify_authorized, except: [:index], unless: :devise_controller?
  # after_action :verify_policy_scoped, only: :index, unless: :devise_controller?

  protect_from_forgery prepend: true
  before_action :set_paper_trail_whodunnit
  around_action :switch_time_zone, :if => :current_admin_user

  private

  def assign_protected_attributes record
    param_key = request['controller'].gsub(/.*\//, '').singularize
    record.policy_for(current_admin_user).set_restricted_params_on_record params[param_key]
  end

  def set_paper_trail_whodunnit
    if current_admin_user
      PaperTrail.request.whodunnit = current_admin_user.id
    end
  end

  def info_for_paper_trail
    return {} unless current_admin_user

    {
      admin_user_id: current_admin_user.id,
      # merchant_id: current_admin_user.merchant_id,
      # acquirer_id: current_admin_user.acquirer_id
    }
  end

  def switch_time_zone(&block)
    Time.use_zone(current_admin_user.timezone, &block) if current_admin_user.timezone
  end
end
