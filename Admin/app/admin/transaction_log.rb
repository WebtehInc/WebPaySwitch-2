ActiveAdmin.register TransactionLog do
  menu parent: "Transaction Archives"
  decorate_with TransactionLogDecorator

  scope :all, default: true, show_count: false
  scope('Offline declines', :offline_declines, show_count: false)
  scope('Offline declines (12h)', :offline_declines, show_count: true) { |scope|
    scope.offline_declines.where("created_at > ?", 12.hours.ago)
  }

  controller do
    def scoped_collection
      super.includes :merchant, :terminal, :client_application_version
    end
  end

  # set up a default search filter on created_at if there's no filter on created_at,
  # it speeds up all queries significantly
  before_action :only => [:index] do
    params['q'] ||= {}.with_indifferent_access
    params_q = params['q']&.to_unsafe_h.with_indifferent_access || {}.with_indifferent_access
    unless params_q.detect{|k, v| k=~/created_at/}
      params['q'].merge!(created_at_gteq: Integer(ENV['DEFAULT_TRANSACTION_CREATED_AT_SCOPE'] || 31).days.ago.strftime("%Y-%m-%d"))
    end
  end

  filter :offline

  filter :batch_id, label: 'Batch ID'
  filter :systan, label: 'SYSTAN'

  filter :masked_pan

  filter :amount, label: 'TRX AMT'
  filter :currency, label: 'TRX CURR'

  filter :merchant_name
  filter :terminal_name
  filter :terminal_tid, label: 'POS TID'
  filter :terminal_mid, label: 'POS MID'

  filter :status
  filter :response_message

  filter :client_application_version_id, label: 'POS AppVer ID'
  filter :merchant_id, label: 'Merchant ID'
  filter :terminal_id, label: 'Terminal ID'

  filter :pos_time
  filter :created_at


  index pagination_total: false do
    enable_fast_load

    id_column

    column :trx_
    column :owner_links
    column :cardholder
    column :amounts
    column :statuses
    column :references

    actions
  end


end
