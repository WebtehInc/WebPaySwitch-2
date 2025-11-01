module Minitest
  def self.plugin_extra_tests_init(*)
    if Rails::TestUnit::Runner.send(:extract_filters, ARGV).empty?
      tests = Rake::FileList['modules/*/test/**/*_test.rb']
      tests.to_a.each { |path| require File.expand_path(path) }
    end
  end
end
