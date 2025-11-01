ActiveAdmin.register TerminalSettlement do
  menu parent: "Terminals"
  decorate_with TerminalSettlementDecorator

  scope :all, show_count: false
  scope :failed

  filter :status
  filter :batch_id, label: 'Batch ID'

  filter :merchant_id, label: 'Merchant ID'
  filter :terminal_id, label: 'Terminal ID'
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
      super.includes :merchant, :terminal
    end
  end

  index pagination_total: false do
    enable_fast_load
    id_column

    column('Merchant') { |resource| resource.link_to_merchant(resource.merchant) }
    column('Terminal') { |resource| resource.link_to_terminal(resource.terminal) }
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

  action_item :management, only: :show do
    link_to "Mark Resolved!", mark_resolved_admin_terminal_settlement_path(terminal_settlement), method: :put, :data => {:confirm => "Are you sure?"} if terminal_settlement.resolvable?
  end

  action_item :collections, only: :show do
    rv = '<BR/>'
    rv << terminal_settlement.link_to_collection(:transaction_archives, search: {
        terminal_id_equals: terminal_settlement.terminal_id,
        batch_id_equals: terminal_settlement.batch_id,
      }, scope: 'settlement', count: false, caption: "Transactions")

    rv << terminal_settlement.link_to_collection(:transaction_archives, search: {
        terminal_id_equals: terminal_settlement.terminal_id,
        batch_id_equals: terminal_settlement.batch_id,
      }, scope: 'double_charge_candidates', caption: 'Double Charge Candidates')

    rv << terminal_settlement.link_to_collection(:audit_logs, count: false, polymorphic: :item)

    rv.html_safe
  end

  member_action :mark_resolved, method: :put do
    redirect_to resource_path, notice: "This entry status was #{resource.status}, can't fix what is not broken" and return unless resource.resolvable?

    resource.mark_resolved!
    redirect_to resource_path, notice: "Resolved!"
  end

end
