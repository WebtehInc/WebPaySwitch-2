module ApplicationHelper

  # This is helper method to be included inside index block of active_admin views
  def enable_fast_load
    # if we want only super user to have this enabled and to have the ability to change the behavior, I can add line below
    return false unless current_admin_user.super?

    session['fast_load'] = true if session['fast_load'].nil?
    session_fast_load = session['fast_load']

    # I had to dive deep into active admin's index to find the possibility to do it this way
    # This disables or enables pagination count depending on the @session_fast_load variable that is toggled through admin's UI
    if session_fast_load
      active_admin_config.get_page_presenter(:index).options.merge!(pagination_total: false)
    else
      active_admin_config.get_page_presenter(:index).options.delete(:pagination_total)
    end
  end
end
