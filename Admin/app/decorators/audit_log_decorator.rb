class AuditLogDecorator < ApplicationDecorator
  delegate_all

  delegate :admin_user, to: :model

  delegate :item_type, :item_id, :created_at, to: :model, prefix: :log


  class NullRecord < Struct.new(:item_type, :item_id)
    def to_s; "Unresolvable record TYPE: #{item_type}, ID: #{item_id}"; end
  end

  def item
    if log_versionable.is_a?(NullRecord)
      log_versionable.to_s
    else
      h.link_to log_item_type.to_s + ': ' + log_versionable&.decorate.to_s, [:admin, log_versionable]
    end
  end

  def log_versionable
    model.versionable || NullRecord.new(log_item_type, log_item_id)
  end

  def modified_at
    log_created_at.to_s :long
  end

  def changes
    return '' unless object_changes
    object_changes.except('created_at', 'updated_at', 'id').keys.sort.join(", ")
  end

  def admin
    if admin_user
      h.link_to admin_user.email, [:admin, admin_user]
    else
      'unknown user'
    end
  end


end
