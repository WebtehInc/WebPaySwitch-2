ActiveAdmin.register AcquirerSettlement do
  menu parent: "Acquirers"
  decorate_with AcquirerSettlementDecorator

  filter :status
  filter :batch_id, label: 'Batch ID'
  filter :business_date

  filter :acquirer_id, label: 'Acquirer ID'
  filter :created_at

  filter :authorize_count
  filter :authorize_amount
  filter :purchase_count
  filter :purchase_amount
  filter :capture_count
  filter :capture_amount
  filter :void_count
  filter :void_amount
  filter :refund_count
  filter :refund_amount

  controller do
    def scoped_collection
      super.includes :acquirer
    end
  end

  index pagination_total: false do
    enable_fast_load
    id_column

    column('Acquirer') { |resource| resource.link_to_acquirer(resource.acquirer) }
    column 'Business<BR/>Date'.html_safe, :business_date
    column 'Batch<BR/>ID'.html_safe, :batch_id

    column :status
    column :created_at

    column 'AUTH<BR/>CNT'.html_safe, :authorize_count
    column 'AUTH<BR/>AMT'.html_safe, :authorize_amount
    column 'PURCH<BR/>CNT'.html_safe, :purchase_count
    column 'PURCH<BR/>AMT'.html_safe, :purchase_amount
    column 'CAPT<BR/>CNT'.html_safe, :capture_count
    column 'CAPT<BR/>AMT'.html_safe, :capture_amount
    column 'VOID<BR/>CNT'.html_safe, :void_count
    column 'VOID<BR/>AMT'.html_safe, :void_amount
    column 'RFND<BR/>CNT'.html_safe, :refund_count
    column 'RFND<BR/>AMT'.html_safe, :refund_amount

    column :updated_at

    actions
  end

  action_item :collections, only: :show do
    rv = '<BR/>'
    rv << acquirer_settlement.link_to_collection(:transaction_archives, search: {
        acquirer_id_equals: acquirer_settlement.acquirer_id,
        acq_batch_id_equals: acquirer_settlement.batch_id,
        scope: 'settlement'
      }, count: false, caption: "Transactions")
    rv.html_safe
  end

end
