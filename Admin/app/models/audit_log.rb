class AuditLog < ActiveRecord::Base
  self.table_name = 'versions'

  belongs_to :versionable, polymorphic: true,
    foreign_key: :item_id, foreign_type: :item_type

  belongs_to :admin_user

end
