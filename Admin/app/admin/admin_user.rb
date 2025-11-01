ActiveAdmin.register AdminUser do
  menu parent: "Administration"
  decorate_with AdminUserDecorator

  free_fields = [:email, :password, :password_confirmation, :timezone]
  permit_params do
    permitted = free_fields
    permitted
  end

  before_save do |admin_user|
    assign_protected_attributes admin_user
  end

  form do |f|
    effective_params = params['admin_user'] || params

    f.semantic_errors # shows errors on :base

    f.input :merchant_id if current_active_admin_user.super?
    f.input :acquirer_id if current_active_admin_user.super?

    ( free_fields - [:role, :timezone]).each do |free_field|
      f.input free_field
    end
    f.input :role, as: :select, collection: AdminUser::ROLES if current_active_admin_user.super?
    f.input :timezone, :label => 'Select timezone', :as => :select, :collection => TZInfo::Timezone.all_country_zone_identifiers.sort

    f.actions         # adds the 'Submit' and 'Cancel' buttons
  end

  action_item :collections, only: :show do
    rv = '<BR/>'
    rv << admin_user.link_to_collection(:audit_logs_by_user, caption: 'User activity',
      controller: :audit_logs, search: { 'admin_user_id_equals' => admin_user.id })
    rv << admin_user.link_to_collection(:audit_logs, count: false, polymorphic: :item)
    rv.html_safe
  end

  index do
    selectable_column
    id_column
    column :email
    column :current_sign_in_at
    column :sign_in_count
    column :created_at
    column :timezone
    actions
  end

  filter :email
  filter :current_sign_in_at
  filter :sign_in_count
  filter :created_at
  filter :timezone

  show do
    attributes_table do
      # We want to keep the existing columns
      AdminUser.column_names.each do |column|
        row column
      end

      # if current_active_admin_user.super?
      #   row :login_as do
      #     link_to "Login as user", login_as_admin_admin_user_path(admin_user), :target => '_blank'
      #   end
      # end
    end
  end

  action_item :user_actions, only: :show do
    rv = ''
    rv << link_to('Unlock!', unlock_user_admin_admin_user_path(admin_user), method: 'post') if current_active_admin_user.super?
    rv.html_safe
  end

  member_action :unlock_user, method: :post do
    raise "forged request!" unless current_active_admin_user.super?

    user = AdminUser.find(params[:id])
    user.unlock_user!
    redirect_to admin_admin_user_path(user), notice: "User was successfully unlocked"
  end

  # Allows admins to login as a user
  # member_action :login_as, :method => :get do
  #   raise "forged request!" unless current_active_admin_user.super?
  #
  #   user = AdminUser.find(params[:id])
  #   sign_in(user, bypass: true)
  #   redirect_to admin_dashboard_path
  # end

end
