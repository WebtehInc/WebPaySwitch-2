require "roda"
require "rack/test"
require 'sidekiq/testing'

require 'pry-byebug'

# Load the App in the appropriate ENV
ENV['RACK_ENV'] = 'test'

# load whole app
require './config/environment'

if ENV['DATABASE_URL'] && ENV['DATABASE_URL'] !~ /_test/
  raise "don't want to run tests since DATABASE_URL doesn't contain _test, I'm scared to drop a production database"
end

if ENV['ARCHIVE_DATABASE_URL'] && ENV['ARCHIVE_DATABASE_URL'] !~ /_test/
  raise "don't want to run tests since ARCHIVE_DATABASE_URL doesn't contain _test, I'm scared to drop a production database"
end

ENV['INSTALLATION'] ||= 'Heroku'

# go to InfoSwitch#pci_dss? if you want to switch PCI DSS masking off in tests

RSpec.configure do |config|
  config.filter_run :focus => true
  config.run_all_when_everything_filtered = true

  config.before(:all) do
    REDIS.with{|redis| redis.flushdb}
  end

  config.before(:each) do
    WebMock.allow_net_connect!
    AppLogger.log_level = ENV['LOG_LEVEL'].try(:to_sym) || :error

    TestableSecureRandom.make_random!
    $online_transporter_in_tests = false

    Sidekiq::Testing.fake!
    $infoswitch_gw_msgs = []
    AppCallback::GlobalCallbacks.set []
    $__transaction_store__do_not_store_requests_probability = 1


    $test_run_uid = SecureRandom.uuid.freeze
    # Wipe the database before you start
    DB.tables.each do |table|
      DB[table].truncate(cascade: true)
      DB.reset_primary_key_sequence(table)
    end

    config.after(:each) do
      Sidekiq::Worker.clear_all
      $pry = false

      $TEST_COMMIT_BLOCK_EXCEPTION = false
      Timecop.return
    end

  end
end
# class UnitTest < MiniTest::Spec

# require_relative "helpers/minitest_dyslexia_helper"
# include MinitestDyslexiaHelper

# require_relative 'helpers/my_test'
# include MyTest



def make_tests_deterministic
  DB.tables.each do |table|
    # skip truncating raw messages because it will produce deadlock with
    # terminals table, and it will be truncated anyway through cascade option
    # without this option, http_notifier_test.rb fails
    # see #608 for details.
    # next if table == :raw_messages

    DB[table].delete
    DB.reset_primary_key_sequence(table)
  end

  DB.execute("alter sequence transaction_reference_number_seq restart;")

  Timecop.freeze(DateTime.parse('2020-06-24 13:38:22 UTC'))

  TestableSecureRandom.make_deterministic!('my seed')
end


# end

# class IntegrationTest < UnitTest

#   include Rack::Test::Methods

#   OUTER_APP = Rack::Builder.parse_file('config.ru').first


#   def app
#     OUTER_APP
#   end

#   def request
#     Rack::MockRequest.new(app)
#   end


#   private

#   # extract me to a api-wide superclass/module
#   def api_call path, request, options = {}
#     if request.is_a?(Hash)
#       raw_request = request.to_json
#     else
#       raw_request = request
#       request = {}
#     end
#     authenticity_token = options[:authenticity_token] || request[:authenticity_token]
#     non_json_response = options.delete(:non_json_response)

#     headers = {}
#     # it's actually a 'Authorization: ' header that gets mapped internally by rack to HTTP_AUTHORIZATION
#     if options[:secret]
#       resolver = ApiAuthorization::DummyResolver.new(authenticity_token, options[:secret])
#     else
#       resolver = ApiAuthorization::TerminalResolver
#     end
#     headers['HTTP_AUTHORIZATION'] = ApiAuthorization::Authorizer.mock_authorization_header(resolver, authenticity_token, path, raw_request)

#     response = post path, raw_request, headers

#     return response if non_json_response

#     rv = nil
#     begin
#       rv = JSON.parse(response.body)
#     rescue Exception
#       fail "expected to see a JSON body, got #{response.inspect}"
#     end

#     rv.symbolize_keys
#   end

# end

# # Load the helpers
InfoSwitch.require_files "./test/helpers/**/*.rb"

# # Load the module tests
InfoSwitch.require_files "./modules/*/test/test_helper.rb"

# # Print statistics in the end
# unless $PARALLEL_EXECUTION
#   Minitest.after_run do
#     puts
#     puts "Total InfoSwitch Gateway requests: #{$infoswitch_gw_request_count.to_i}"
#     puts "       * total time: #{$infoswitch_gw_time_spent.to_f}"
#     puts "       * requests / second: #{($infoswitch_gw_request_count.to_f / $infoswitch_gw_time_spent.to_f).round}" if $infoswitch_gw_time_spent.to_f > 0
#     puts "Total InfoSwitch Crypto requests: #{$infoswitch_crypto_request_count.to_i}"
#     puts "       * total time: #{$infoswitch_crypto_time_spent.to_f}"
#     puts "       * requests / second: #{($infoswitch_crypto_request_count.to_f / $infoswitch_crypto_time_spent.to_f).round}" if $infoswitch_crypto_time_spent.to_f > 0
#   end
# end

def github_actions?
  ENV["GITHUB_ACTIONS"]
end
