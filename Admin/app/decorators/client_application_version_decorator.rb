class ClientApplicationVersionDecorator < ApplicationDecorator
  delegate_all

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

  def parameters
    rv = '<PRE>' + JSON.pretty_generate(object.parameters) + '</PRE>'

    rv.html_safe
  end

end
