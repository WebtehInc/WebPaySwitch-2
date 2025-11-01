class TerminalKey < Sequel::Model

  def save_changes_and_log options = {}
    except = [:created_at, :updated_at]
    AuditLog.save_changes_and_log(self, {except: except}.merge(options))
  end

end
