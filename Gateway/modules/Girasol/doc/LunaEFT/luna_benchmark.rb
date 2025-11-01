require_relative("./config/environment")
require_relative("./modules/Girasol/doc/LunaEFT/luna_eft_benchmark_script")

l = LunaEftClient.new

fs = 6000.times.map{ Concurrent::Future.execute{ l.api_call } }; false
fs.map{|f| f.value}
