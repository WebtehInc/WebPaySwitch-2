module Gateway::CommonImplementations
  class NullBalancer < Gateway::BaseBalancer
    Gateway::Registry.trx_balancers.add('NullBalancer' => self)

    # It will never return a TACQ
    def call ctx
      nil
    end

  end
end
