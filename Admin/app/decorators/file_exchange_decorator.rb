class FileExchangeDecorator < ApplicationDecorator
  delegate_all


  def owner_links
    rv = []

    rv << "M: "  + link_to_merchant(merchant) if merchant
    rv << "A: "  + link_to_acquirer(acquirer) if acquirer

    rv.
      join("<br/>").
      html_safe
  end

  def processing_data
    rv = []

    rv << "CNT: #{model.record_count}"
    if model.meta_data['time_spent']
      time_spent = model.meta_data['time_spent']
      rv << "TIME: #{time_spent.round(1)}s"
      rv << "#{(model.record_count / time_spent).round(2)} rec/s" if model.record_count.to_i > 0
    end

    rv.
      join("<br/>").
      html_safe
  end

end
