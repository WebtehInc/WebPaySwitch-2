ActiveAdmin.register Merchant do
  menu parent: "Terminals"
  decorate_with MerchantDecorator
  config.filters = true

  filter :name
  filter :authenticity_token
  filter :callbacks_cont, label: "Callbacks search"
  filter :custom_attributes_cont, label: "Custom attributes search"
  json_editor

  free_fields = [:name, :card_settings, :authenticity_token, :api_secret, :callbacks, :custom_attributes]

  permit_params do
    permitted = free_fields
    permitted
  end

  index pagination_total: false do
    enable_fast_load
    id_column

    column :id
    column :name
    column :callbacks
    column :custom_attributes
    column :created_at
    column :updated_at

    actions
  end

  form do |f|
    effective_params = params['merchant'] || params

    f.semantic_errors # shows errors on :base
    ( free_fields - [:callbacks, :custom_attributes] ).each do |free_field|
      f.input free_field
    end
    f.input :callbacks,           as: :json, editor_options: { modes: ["code", "text"] }
    f.input :custom_attributes,   as: :json, editor_options: { modes: ["code", "text"] }
    f.actions         # adds the 'Submit' and 'Cancel' buttons
  end

  action_item :collections, only: :show do
    rv = '<BR>'
    rv << merchant.link_to_collection(:transaction_archives, count: false, caption: "Transactions")
    rv << merchant.link_to_collection(:terminals, count: false)
    rv << merchant.link_to_collection(:audit_logs, count: false, polymorphic: :item)

    rv.html_safe
  end
end
