class Hash

  def deep_fix_utf8(arg = self)
    case arg
      when Hash
        Hash[arg.map do |k, v|
          [ fix_utf8_for_element(k), deep_fix_utf8(v) ]
        end]
      else
        fix_utf8_for_element(arg)
    end
  end

  def deep_value_map! options = {}
    recursion_path = options.delete(:__recursion_path) || []
    value_map = options[:map]

    each do |k, v|
      if v.is_a?(Hash)
        self[k] = v.deep_value_map!(options.merge(__recursion_path: recursion_path << k))
      else
        self[k] = value_map.call(k, v, recursion_path) if value_map
      end
    end

    self
  end

  # From here: https://stackoverflow.com/questions/16797617/how-to-remove-nested-keys-from-a-hash-list-in-rails
  #
  # def deep_except(key)
  #   r = Marshal.load(Marshal.dump(self)) # deep copy the hashtable
  #   r.deep_except!(key)
  # end
  #
  # def deep_except!(key)
  #   self.except!(key)
  #   self.each do |_, v| # essentially dfs traversal calling except!
  #     v.deep_except!(key) if v.is_a?(Hash)
  #   end
  # end

  def deep_dup
    rv = dup

    each do |k, v|
      if v.is_a?(Hash)
        rv[k] = v.deep_dup
      end
    end

    rv
  end

  def deep_clone
    rv = clone

    each do |k, v|
      if v.is_a?(Hash)
        rv[k] = v.deep_clone
      end
    end

    rv
  end

  def dup_and_deblankify
    rv = deep_dup
    rv.deep_delete_blanks
    rv
  end

  def deep_delete_blanks options = {}
    rv = {}

    each do |k, v|
      if v.is_a?(Hash)
        rv[k] = v.deep_delete_blanks(options)
      end
    end
    rv.merge!(delete_blanks)

    rv
  end

  def delete_blanks(options = {})
    return_self = options.delete(:return_self)
    if return_self
      rv = clone
      rv.delete_blanks(return_self: false)
      return rv
    end

    rv = {}
    each do |k, v|
      rv[k] = delete(k) if v.blank?
    end

    rv
  end


  private

  def fix_utf8_for_element(arg)
    if arg.is_a? String
      rv = arg.frozen? ? arg.dup : arg
      rv.force_encoding('UTF-8')
    else
      arg
    end
  rescue Exception => e
    "invalid UTF-8 byte sequence"
  end

end
