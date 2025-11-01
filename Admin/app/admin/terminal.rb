ActiveAdmin.register Terminal do
  decorate_with TerminalDecorator

  filter :name
  filter :authenticity_token
  filter :application_version
  filter :tid
  filter :mid
  filter :configured_at
  filter :merchant_id
  filter :status
  filter :last_configure_terminal_at
  filter :last_settlement_at
  filter :updated_at
  filter :load_balancer
  filter :installment_options
  filter :default_acquirer_logid
  filter :debug
  filter :terminal_parameters_cont, label: "Terminal parameters"
  filter :parameter_version_host

  filter :security_profile

  scope 'Not-settled Terminals', :not_settled_terminals

  json_editor

  free_fields = [:name, :tid, :mid, :status, :load_balancer, :default_acquirer_logid, :installment_options, :attended, :location_indicator, :debug, :authenticity_token, :secret, :tmk_kcv, :tmk, :terminal_parameters, :security_profile]

  permit_params do
    permitted = free_fields
    permitted
  end

  before_save do |terminal|
    assign_protected_attributes terminal
  end

  controller do
    def scoped_collection
      super.includes :merchant, :terminal_acquiring_accounts, :acquirers
    end
  end

  index pagination_total: false do
    enable_fast_load
    id_column

    column :owner_links
    column :identification
    column :routing
    column :health
    column :audit

    actions
  end

  form do |f|
    effective_params = params['terminal'] || params

    f.semantic_errors # shows errors on :base
    f.input :merchant_id unless current_active_admin_user.merchant_scoped?(nil)
    ( free_fields - [:status, :terminal_parameters, :security_profile]).each do |free_field|
      f.input free_field
    end
    f.input :terminal_parameters, as: :json, editor_options: { modes: ["code", "text"] }
    f.input :status, as: :select, collection: Terminal::STATUSES
    f.input :security_profile, as: :select, collection: Terminal.security_profiles
    f.actions         # adds the 'Submit' and 'Cancel' buttons
  end

  member_action :clone, method: :post do
    rv = Terminal::Clone[resource.model]
    redirect_to admin_terminal_path(rv[:terminal]), notice: "Terminal was successfully cloned!"
  end

  action_item :nested_resources, only: :show do
    rv = ''
    rv << link_to('Create TACQ',    controller: :terminal_acquiring_accounts, action: :new, merchant_id: terminal.merchant_id, terminal_id: terminal.id)
    rv << link_to('Clone Terminal', clone_admin_terminal_path(terminal), method: :post, :data => {:confirm => "Are you sure?"})
    rv.html_safe
  end

  action_item :collections, only: :show do
    rv = '<BR/>'
    rv << terminal.link_to_collection(:terminal_acquiring_accounts)
    rv << terminal.link_to_collection(:transaction_archives, count: false, caption: "Transactions")
    rv << terminal.link_to_collection(:transaction_archives, search: { terminal_id_eq: terminal.id, batch_id_null: true }, count: false, caption: "Transactions (current batch)")
    rv << terminal.link_to_collection(:events)
    rv << terminal.link_to_collection(:terminal_keys)
    rv << terminal.link_to_collection(:terminal_settlements, count: false)
    rv << terminal.link_to_collection(:terminal_acquirer_settlements, count: false)
    rv << terminal.link_to_collection(:audit_logs, count: false, polymorphic: :item)
    rv.html_safe
  end

  action_item :only => :index do
    link_to 'Upload CSV', :action => 'upload_csv'
  end

  collection_action :upload_csv do
    render "admin/csv/upload_csv"
  end

  collection_action :import_csv, :method => :post do
    rv = Terminal::CsvImport[params[:dump][:file]]
    case rv[:status]
      when 'success'
        redirect_to({:action => :index}, :notice => rv[:message])
      else
        redirect_to({:action => :index}, :alert => "#{rv[:status]}: #{rv[:message]}")
    end
  end

  collection_action 'invalid_tacqs_report' do
    headers['Content-Type'] = 'text/csv; charset=utf-8' # In Rails 5 it's set to HTML??
    headers['Content-Disposition'] = %{attachment; filename="invalid_tacqs_report.csv"}

    headers['X-Accel-Buffering'] = 'no'
    headers['Cache-Control'] = 'no-cache'

    self.response_body = Enumerator.new do |lines|
      InvalidTacqsReport[stream: lines]
    end
  end
end
