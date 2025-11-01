ActiveAdmin.register Acquirer do
  decorate_with AcquirerDecorator
  config.filters = false

  free_fields = [:name, :logid, :issuer_logid_csv, :manages_link_uptime, :jsecmodule_node, :jsecmodule_url, :gateway, :dcc_provider, :pin_key_label]

  permit_params do
    permitted = free_fields
    permitted
  end

  index pagination_total: false do
    enable_fast_load
    id_column

    column :logid
    column :name
    column :active_links
    column :created_at
    column :updated_at

    actions
  end

  member_action :toggle_acquirer_link_state, method: :get do; end
  controller do
    def toggle_acquirer_link_state
      acquirer = Acquirer.find(params[:id].to_i)
      if acquirer.jsecmodule_url.nil?
        redirect_to admin_acquirer_path(acquirer), :alert=>'No links found'
        return
      end

      current_links = acquirer.jsecmodule_url.split(',')
      inactive_links_count = current_links.select{ |link| link.end_with?('/inactive') }.count

      # If there is one inactive link, make all the other inactive as well.
      # If all links are inactive, make every link active
      if inactive_links_count < current_links.size
        toggle_message = 'All Acquirer links are now inactive'
        current_links.map! { |link| link.end_with?('/inactive') ? link : link + '/inactive' }
      else
        toggle_message = 'All Acquirer links are now active'
        current_links.map! { |link| link.gsub('/inactive', '') }
      end

      acquirer.update(jsecmodule_url: current_links.join(','))
      redirect_to admin_acquirer_path(acquirer), :notice=>toggle_message
    end
  end

  form do |f|
    effective_params = params['acquirer'] || params

    f.semantic_errors # shows errors on :base
    ( free_fields ).each do |free_field|
      f.input free_field
    end
    f.actions         # adds the 'Submit' and 'Cancel' buttons
  end

  action_item :collections, only: :show do
    rv = '<BR/>'
    rv << acquirer.link_to_collection(:transaction_archives, count: false, caption: "Transactions")
    rv << acquirer.link_to_collection(:acquirer_settlements, count: false)
    rv << acquirer.link_to_collection(:audit_logs, count: false, polymorphic: :item)
    rv.html_safe
  end

  action_item :view, only: :show do
    link_to 'Toggle AcquirerLink Active/Inactive State', toggle_acquirer_link_state_admin_acquirer_path(acquirer)
  end


end
