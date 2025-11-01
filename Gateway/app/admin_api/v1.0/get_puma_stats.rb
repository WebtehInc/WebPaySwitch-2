module AdminApi::V10
  class GetPumaStats
    extend ClassFunctional

    def self.call
      rv = Yabeda::Puma::Plugin::Statistics::Fetcher.call
      rv
    end
  end
end
