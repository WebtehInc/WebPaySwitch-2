ActiveAdmin.register AuditLog do
  menu parent: "Administration"
  decorate_with AuditLogDecorator

  config.filters = false

  controller do
    def scoped_collection
      # TODO: this would be great, but then index would break if a class got renamed, which is argh,
      # let's try to live with slower queries here
      #
      # super.includes :admin_user, :versionable

      super.includes :admin_user
    end
  end

  index pagination_total: false do
    enable_fast_load
    id_column

    column :item
    column :modified_at
    column :admin
    column :changes

    actions
  end



end
