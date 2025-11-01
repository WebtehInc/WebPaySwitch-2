ActiveAdmin.register TerminalAcquirerSettlement do
  menu parent: "Terminals"
  decorate_with TerminalAcquirerSettlementDecorator

  filter :status
  filter :batch_id, label: 'Batch ID'

  filter :merchant_id, label: 'Merchant ID'
  filter :terminal_id, label: 'Terminal ID'
  filter :terminal_acquiring_account_id, label: 'TACQ ID'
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
      super.includes :merchant, :terminal, :terminal_acquiring_account, :acquirer
    end
  end

  csv do
    column('Merchant') { |resource| resource.merchant&.name }
    column('Terminal') { |resource| resource.terminal&.name}
    column('Terminal Authenticity token') { |resource| resource.terminal&.authenticity_token }

    column('TACQ name') { |resource| resource.terminal_acquiring_account&.name }
    column('TACQ tid') { |resource| resource.terminal_acquiring_account&.tid }
    column('TACQ mid') { |resource| resource.terminal_acquiring_account&.mid }

    column :batch_id

    column :status
    column :created_at

    column :authorize_count
    column :authorize_amount
    column :purchase_count
    column :purchase_amount
    column :capture_count
    column :capture_amount
    # column :void_count
    # column :void_amount
    column :refund_count
    column :refund_amount

    column :updated_at
  end

  index pagination_total: false do
    enable_fast_load
    id_column

    column('Merchant') { |resource| resource.link_to_merchant(resource.merchant) }
    column('Terminal') { |resource| resource.link_to_terminal(resource.terminal) }
    column('TACQ') { |resource| resource.link_to_tacq(resource.terminal_acquiring_account) }
    column('Acquirer') { |resource| resource.link_to_acquirer(resource.acquirer) }

    column :batch_id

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
    rv << terminal_acquirer_settlement.link_to_collection(:transaction_archives, search: {
        terminal_acquiring_account_id_equals: terminal_acquirer_settlement.terminal_acquiring_account_id,
        tacq_batch_id_equals: terminal_acquirer_settlement.batch_id,
        scope: 'settlement'
      }, count: false, caption: "Transactions")
    rv.html_safe
  end

end
