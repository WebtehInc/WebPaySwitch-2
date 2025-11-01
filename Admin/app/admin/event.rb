ActiveAdmin.register Event do
  menu parent: "Administration"
  decorate_with EventDecorator

  filter :error_class_or_error_message_cont, label: "Error message"
  filter :count
  filter :worker
  filter :merchant_id
  filter :terminal_id
  filter :transaction_id
  filter :backtrace
  filter :created_at

  controller do
    def scoped_collection
      super.includes :merchant, :terminal, :a_transaction
    end
  end

  index pagination_total: false do
    enable_fast_load
    id_column

    column :time_and_place
    column :severity
    column :error_message
    column :counter
    column :references

    actions
  end

end
