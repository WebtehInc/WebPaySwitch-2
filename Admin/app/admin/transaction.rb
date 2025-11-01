ActiveAdmin.register Transaction do
  menu parent: "Transaction Archives"
  decorate_with TransactionDecorator

  filter :transaction_type
  filter :status

  filter :reference_number, label: 'POS RRN'
  filter :acq_reference_number, label: 'ACQ RRN'
  filter :approval_code, label: 'Approval Code'
  filter :systan, label: 'SYSTAN'

  filter :masked_pan
  filter :ch_brand
  filter :ch_issuer

  filter :card_data_entry
  filter :cardholder_authentication
  filter :installments,  as: :numeric
  filter :dcc_performed, as: :boolean
  filter :offline,       as: :boolean

  filter :response_code
  filter :response_message
  filter :acq_response_code
  filter :acq_response_message

  filter :batch_id, label: 'POS Batch ID'
  filter :tacq_batch_id, label: 'TACQ batch ID'
  filter :acq_batch_id, label: 'ACQ batch ID'

  filter :amount, label: 'TRX AMT'
  filter :acq_amount, label: 'BILL AMT'
  filter :currency, label: 'TRX CURR'
  filter :acq_currency, label: 'BILL CURR'

  filter :tid, label: 'POS TID'
  filter :mid, label: 'POS MID'
  filter :acq_tid, label: 'ACQ TID'
  filter :acq_mid, label: 'ACQ MID'

  filter :client_application_version_id, label: 'POS AppVer ID'
  filter :merchant_id, label: 'Merchant ID'
  filter :terminal_id, label: 'Terminal ID'
  filter :terminal_acquiring_account_id, label: 'TACQ ID'
  filter :acquirer_id, label: 'Acquirer ID'

  filter :time_spent

  filter :created_at
  filter :hashed_pan_start, label: 'HASHED PAN', placeholder: "Starts with..."
  filter :custom_attributes_data_cont, label: "Custom attributes data search", if: proc{ current_admin_user.role == 'super' }

  filter :cc_issuer
  filter :cc_brand

  # set up a default search filter on created_at if there's no filter on created_at,
  # it speeds up all queries significantly
  before_action :only => [:index] do
    params['q'] ||= {}.with_indifferent_access
    params_q = params['q']&.to_unsafe_h.with_indifferent_access || {}.with_indifferent_access
    unless params_q.detect{|k, v| k=~/created_at/}
      params['q'].merge!(created_at_gteq: Integer(ENV['DEFAULT_TRANSACTION_CREATED_AT_SCOPE'] || 31).days.ago.strftime("%Y-%m-%d"))
    end
  end

  controller do
    include CsvStreamable
    before_action :reload_scopes

    def reload_scopes
      # if fast_load is true, show_count equals to false
      session_fast_load = session['fast_load']
      show_count_value = (session_fast_load != true)
      resource = active_admin_config
      resource.scopes.clear

      scopes = [
        {name: 'all', method: nil, options: {default: true}},
        {name: 'Settlement', method: :settlement},
        {name: 'Interesting declines', method: :interesting_declines},
        {name: 'Interesting declines (12h)', method: :interesting_declines_12h}
      ].each do |scope|
        scope[:options].nil? ? (scope[:options] = { show_count: show_count_value }) : scope[:options].merge!(show_count: show_count_value)
        resource.scopes << (ActiveAdmin::Scope.new scope[:name], scope[:method], scope[:options] )
      end
    end

    def scoped_collection
      rv = super.includes :merchant, :terminal, :terminal_acquiring_account, :acquirer
      rv = rv.double_charge_candidates if params['scope'] == 'double_charge_candidates'
      rv
    end

    def index
      if request.format == :csv
        max_records = self.class.const_get(:CSV_EXPORT_LIMIT)
      elsif request.format == :html
        # do nothing
      else
        max_records = self.class.const_get(:JSON_EXPORT_LIMIT)
      end

      presentable_collection = collection.ransack.result.offset(nil).limit(max_records)

      index! do |format|
        format.html
        format.json { render json: presentable_collection.map{|t| t.hash_for_client_export(timezone: current_admin_user.timezone)} }
        format.csv { render_csv("transaction_report", presentable_collection) }
      end
    end

  end

  index pagination_total: false, download_links: [:csv, :json] do
    enable_fast_load

    id_column

    column :trx
    column :owner_links
    column :cardholder
    column :amounts
    column :statuses
    column :references

    actions
  end

  show do
    special_keys_to_display = ['merchant_id', 'terminal_id', 'terminal_acquiring_account_id', 'acquirer_id']

    panel "Transaction Details" do
      attributes_table_for transaction do
        transaction.attributes.each do |key, value|
          if special_keys_to_display.include? key.to_s
            key = key.chomp '_id'
          end

          if key == 'hashed_pan'
            key = key.to_s + '_code'
          end

          row key.to_sym
        end
      end
    end
    active_admin_comments
  end

  breadcrumb do
    [link_to('Admin', admin_root_path), link_to('Transactions Archive', admin_transaction_archives_path)]
  end

end
