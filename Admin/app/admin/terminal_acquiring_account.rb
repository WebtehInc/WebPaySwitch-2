ActiveAdmin.register TerminalAcquiringAccount do
  menu parent: "Terminals"
  decorate_with TerminalAcquiringAccountDecorator

  filter :status

  filter :logid
  filter :name
  filter :address
  filter :city
  filter :country
  filter :postal_code
  filter :mcc

  filter :tid, label: 'ACQ TID'
  filter :mid, label: 'ACQ MID'

  filter :merchant_id, label: 'Merchant ID'
  filter :terminal_id, label: 'Terminal ID'
  filter :acquirer_id, label: 'Acquirer ID'

  free_fields = [:logid, :tid, :mid, :mcc, :name, :city, :country, :postal_code, :status, :address ]

  permit_params do
    permitted = free_fields
    permitted
  end

  before_save do |tacq|
    assign_protected_attributes tacq
  end

  form do |f|
    effective_params = params['terminal_acquiring_account'] || params

    f.semantic_errors # shows errors on :base
    if params['action'] == 'new' || params['action'] == 'create'
      f.input :acquirer_logid, input_html: {value: effective_params['acquirer_logid']}
      f.input :merchant_id, input_html: {value: effective_params['merchant_id']} unless current_active_admin_user.merchant_scoped?(nil)
      f.input :terminal_id, input_html: {value: effective_params['terminal_id']}
    end

    ( free_fields - [:status, :country] ).each do |free_field|
      f.input free_field
    end
    f.input :country, as: :string
    f.input :status, as: :select, collection: TerminalAcquiringAccount::STATUSES
    f.actions         # adds the 'Submit' and 'Cancel' buttons
  end


  index pagination_total: false do
    enable_fast_load
    id_column

    column :identification
    column :shop_info
    column :health
    column :audit

    actions
  end

  action_item :collections, only: :show do
    rv = '<BR>'
    rv << terminal_acquiring_account.link_to_collection(:transaction_archives, count: false, caption: "Transactions")
    rv << terminal_acquiring_account.link_to_collection(:transaction_archives, search: { terminal_acquiring_account_id_eq: terminal_acquiring_account.id, batch_id_eq: terminal_acquiring_account.batch_id }, count: false, caption: "Transactions (current batch)")
    rv << terminal_acquiring_account.link_to_collection(:terminal_acquirer_settlements, count: false)
    rv << terminal_acquiring_account.link_to_collection(:audit_logs, count: false, polymorphic: :item)

    rv.html_safe
  end

  action_item :only => :index do
    link_to 'Upload CSV', :action => 'upload_csv'
  end

  collection_action :upload_csv do
    render "admin/csv/upload_csv"
  end

  collection_action :import_csv, :method => :post do
    rv = TerminalAcquiringAccount::CsvImport[params[:dump][:file]]
    case rv[:status]
      when 'success'
        redirect_to({:action => :index}, :notice => rv[:message])
      else
        redirect_to({:action => :index}, :alert => "#{rv[:status]}: #{rv[:message]}")
    end
  end

end
