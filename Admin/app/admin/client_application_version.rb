ActiveAdmin.register ClientApplicationVersion do
  menu label: "Application Versions", parent: 'Terminals'
  decorate_with ClientApplicationVersionDecorator

  json_editor

  actions :all

  scope :all, show_count: false
  scope('Live', default: true, show_count: false) { |scope| scope.where(status: ['active', 'deprecated']) }

  filter :logid
  filter :name
  filter :status
  filter :client_type
  filter :callbacks_cont, label: "Callbacks search"
  filter :parameters_cont, label: "Parameters search"

  free_fields = [:logid, :name, :status, :client_type, :callbacks, :parameters]
  permit_params do
    permitted = free_fields
    permitted
  end

  index pagination_total: false do
    enable_fast_load
    id_column

    column :logid
    column :name
    column :client_type
    column "Active", :active_terminals_count
    column :status

    actions
  end

  form do |f|
    f.inputs do
      f.input :logid unless resource.active_terminals_count.to_i > 0
      f.input :name
      f.input :status, as: :select, collection: ClientApplicationVersion::STATUSES
      f.input :client_type, as: :select, collection: ClientApplicationVersion::CLIENT_TYPES
      f.input :parameters, as: :json, editor_options: { modes: ["code", "text"] }
      f.input :callbacks,  as: :json, editor_options: { modes: ["code", "text"] }
    end
    f.actions
  end

  member_action :version_bump, method: [:get, :post] do
    new_cav = resource.object
    if request.get?
      render 'version_bump', locals: {new_cav: new_cav}
    else
      new_cav = new_cav.dup
      new_cav.attributes = params.require(:client_application_version).permit(:logid, :name)
      new_cav.active_terminals_count = -1
      if new_cav.save
        redirect_to admin_client_application_version_path(new_cav), notice: "Version bumped successfully!"
      else
        render 'version_bump', locals: {new_cav: new_cav}
      end
    end
  end

  action_item :nested_resources, only: :show do
    rv = ''
    rv << link_to('Version Bump', controller: :client_application_versions, action: :version_bump, :data => {:confirm => "Are you sure?"})
    rv.html_safe
  end

  action_item :collections, only: :show do
    rv = '<BR/>'
    rv << client_application_version.link_to_collection(:terminals, count: false, primary_key: 'logid', foreign_key: 'application_version')
    rv << client_application_version.link_to_collection(:audit_logs, count: false, polymorphic: :item)
    rv.html_safe
  end

end
