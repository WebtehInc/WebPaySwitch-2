class ArrayStructure

  attr_accessor :ary, :defs, :options

  delegate :<<, :[], :[]=, :shift, :empty?,
    to: :ary

  def initialize ary, defs, options = {}
    @ary = ary
    @defs = defs.freeze
    @options = options.freeze
  end

  def find id
    idx = defs.each_with_index.detect{|d, idx| d[:id] == id}[1]
    ary[idx]
  end

  def clone
    rv = super
    rv.ary = rv.ary.clone
    rv.defs = rv.defs.clone
    rv.options = rv.options.clone
    rv
  end

  def freeze
    rv = super
    rv.ary = rv.ary.freeze
    rv.defs = rv.defs.freeze
    rv.options = rv.options.freeze
    rv
  end

end
