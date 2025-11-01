class ApplicationDecorator < Draper::Decorator
  delegate_all

  def link_to_transaction trx
    return "" unless trx
    h.link_to(trx.id.to_s, [:admin, trx])
  end

  def link_to_merchant merchant
    return "" unless merchant
    h.link_to(merchant.name.to_s, [:admin, merchant])
  end

  def link_to_terminal terminal
    return "" unless terminal
    h.link_to(terminal.name.to_s, [:admin, terminal])
  end

  def link_to_tacq tacq
    return "" unless tacq
    h.link_to(tacq.tid.to_s + " " + tacq.mid.to_s, [:admin, tacq])
  end

  def link_to_acquirer acquirer
    return "" unless acquirer
    h.link_to(acquirer.name.to_s, [:admin, acquirer])
  end

  # ApplicationDecorator.new(User.last).h.link_to 'Profile', controller: 'admin/videos', 'q' => {'user_id' => User.last.id}
  def link_to_collection resource_name, options = {}
    rv = LinkToCollection[model, resource_name, options]
    h.link_to rv[:caption], rv[:link_to_options]
  end

end
