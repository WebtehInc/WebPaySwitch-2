# Hmf, https://github.com/info-sig/InfoSwitch/issues/130
require_relative 'set_rack_env_and_load_gems'

# logging section
$stdout.sync = true
AppLogger.log_level = ENV['LOG_LEVEL'].try(:to_sym) || :debug

# load initializers in alphabetical order
Dir["./config/initializers/*.rb"].sort.each {|file| require file }

# load libraries
Dir["./lib/**/*.rb"].sort.each {|file| require file }

# load application base
InfoSwitch.require_files "./app/base/*.rb"

# load models
InfoSwitch.require_files "./app/models/**/*.rb"

# load client APIs
require_relative '../app/client_api'
require_relative '../app/mifare'
require_relative '../app/merchant_api'
require_relative '../app/direct_payment_api'
require_relative '../app/admin_api'

# load the module(s)
Dir["./modules/*/environment.rb"].sort.each {|file| require file }

require_relative "redis_and_sidekiq"
