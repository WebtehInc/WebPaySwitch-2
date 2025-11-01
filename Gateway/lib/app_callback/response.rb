module AppCallback
  class Response < HashWithIndifferentAccess

    attr_accessor :ctx

    def self.factory(ctx, *args, &block)
      rv = new(*args, &block)
      rv.ctx = ctx
      rv
    end

  end
end
