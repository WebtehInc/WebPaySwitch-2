require 'sidekiq-unique-jobs'

SidekiqUniqueJobs.configure do |config|
  config.enabled = (InfoSig.env != :test)
end
