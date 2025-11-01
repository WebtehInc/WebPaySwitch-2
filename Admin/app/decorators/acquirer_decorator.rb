class AcquirerDecorator < ApplicationDecorator
  delegate_all

  def active_links
    if model.manages_link_uptime?
      active_nodes = model.active_links.map do |node_info|
        node_info[:node]
      end
      inactive_nodes = model.jsecmodule_nodes - active_nodes

      rv = []
      rv << "Active: #{active_nodes.sort.join(', ')}"
      rv << "INACTIVE: #{inactive_nodes.sort.join(', ')}" unless inactive_nodes.empty?

      rv.join("<BR/>").html_safe
    else
      "Unmanaged: #{model.jsecmodule_nodes.join(", ")}"
    end
  end

  def to_s
    model.name.to_s + " (" + model.logid.to_s + ")"
  end

end
