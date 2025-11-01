module AppCallback
  module Helpers

    def decline ctx, rc
      AppCallback::Response.factory(ctx,
        status: 'declined',
        message: rc
      )
    end

  end
end
