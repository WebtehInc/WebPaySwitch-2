ActiveAdmin.register TerminalKey do
  menu parent: "Terminals"
  decorate_with TerminalKeyDecorator
  config.filters = false

  action_item :collections, only: :show do
    rv = '<BR/>'
    rv << terminal_key.link_to_collection(:audit_logs, count: false, polymorphic: :item)
    rv.html_safe
  end

end
