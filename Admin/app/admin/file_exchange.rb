ActiveAdmin.register FileExchange do
  menu parent: "Administration"
  decorate_with FileExchangeDecorator

  filter :status
  filter :direction
  filter :created_at
  filter :description
  filter :file_name
  filter :file_path

  filter :acquirer_id

  index do
    id_column

    column :owner_links

    column :direction
    column :description
    column :file_name
    column :processing_data
    column :status
    column :created_at
    column :updated_at

    actions
  end


end
