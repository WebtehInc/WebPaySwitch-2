module ApiHelper
  class TerminalFromAuthenticityToken
    extend ClassFunctional
    include ValidationRaisable
    def self.call ctx, authenticity_token, options = {}
      locally_originated = options.delete(:locally_originated)
      merchant_route = options.delete(:merchant_route)

      if merchant_route
        merchant = Merchant.find_by_authenticity_token(authenticity_token)
        t = ctx.terminal = merchant.terminals_dataset.find_by_authenticity_token(ctx.request[:authenticity_token])
        t || validation_error('invalid authenticity token or terminal not belonging to merchant')
      else
        t = ctx.terminal = Terminal.find_by_authenticity_token(authenticity_token)
        t || validation_error('invalid authenticity token')
      end

      SetTerminalCavFromRequest[ctx, locally_originated: locally_originated]
      t
    end
  end
end
