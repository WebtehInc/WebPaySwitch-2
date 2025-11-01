class MerchantDecorator < ApplicationDecorator
  delegate_all

  def to_s
    name
  end

  def card_settings
    rv = "<PRE>" + model.card_settings.to_s + "</PRE>"
    rv.html_safe
  end

  def callbacks
    rv = '<PRE>' +
      object.callbacks.map do |callback_args|
        callback_args = [callback_args] unless callback_args.is_a?(Array)
        callback = callback_args.shift
        "#{callback}(#{callback_args.join(', ')})"
      end.
          join("\n") +
      '</PRE>'

    rv.html_safe
  end

  def custom_attributes
    rv = '<PRE>' + JSON.pretty_generate(object.custom_attributes) + '</PRE>'

    rv.html_safe
  end
end
