class HashContainer

  delegate :[], :[]=, to: :__hash_container

  def initialize obj = nil
    @__hash_container = blank_hash_container

    set obj
  end

  def self.attributes
    __hash_container_attributes.keys
  end

  def self.attribute name, options = {}
    __hash_container_attributes[name] = options.dup

    define_method name do
      __hash_container[name.to_sym]
    end

    define_method "#{name}=" do |arg|
      __hash_container[name.to_sym] = arg
    end
  end

  def set attributes
    if attributes.is_a?(Hash)
      __hash_container.merge! attributes
    elsif attributes.is_a?(HashContainer)
      __hash_container.merge! attributes.to_h
    elsif attributes.is_a?(NilClass)
      __hash_container # do nothing
    else
      raise ArgumentError.new("unhandled attributes class #{attributes.class}")
    end
  end

  delegate :to_s, :to_h, :keys, to: :__hash_container

  def values
    __hash_container
  end

  def to_pretty_json
    JSON.pretty_generate __hash_container
  end

  def to_json(options = {})
    compacted = options.delete(:compact) if options.is_a?(Hash)

    rv_hash = __hash_container
    if compacted
      rv_hash = rv_hash.select{|k, v| v.present?}
    end

    rv_hash.to_json(options)
  end

  private

  def self.__hash_container_attributes
    @__hash_container_attributes ||= {}
  end

  def blank_hash_container
    Hash[
      self.class.send(:__hash_container_attributes).map do |name, options|
        default = options[:default]
        if default
          [ name, (default.is_a?(Proc) ? default.call : default) ]
        else
          nil
        end
      end.
        compact
    ]
  end

  def __hash_container
    @__hash_container
  end

end
