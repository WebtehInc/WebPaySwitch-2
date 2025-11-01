class AdminUserController < ApplicationController
  before_action :authenticate_admin_user!

  def fast_load_status
    fast_load_status =
      if session['fast_load'].nil?
        true
      else
        session['fast_load']
      end

    render json: {fast_load_status: fast_load_status}
  end

  def toggle_fast_load
    session['fast_load'] = !session['fast_load']
    render json: { fast_load_status: session['fast_load'] }
  end

  def get_user_role
    render json: { user_role: current_admin_user.role }
  end
end
