namespace :db do

  namespace :backend do
    task :install => :environment do
      log_and_go{ ActiveRecord::Base.connection.execute('CREATE SEQUENCE transaction_reference_number_seq START 20000;') }
    end
  end

  namespace :test do
    desc "set up 4 test databases"
    task :setup do
      host = ENV['POSTGRES_HOST'] || "127.0.0.1"
      base_db_url = ENV['DATABASE_URL'] || "postgres://test:test@#{host}:5432/infoswitch_test"
      unless base_db_url =~ /infoswitch_test/
        raise "don't want to migrate test databases, DATABASE_URL doesn't contain infoswitch_test"
      end

      setup_db = lambda do |db_url|
        # ENV['DATABASE_URL'] = db_url
        puts "="*80
        puts "              #{db_url}"
        puts "="*80
        system({"RAILS_ENV" => 'test', "DATABASE_URL" => db_url}, "bin/rails db:environment:set; rake db:schema:load")
      end

      futures = []
      futures << Concurrent::Future.execute{ setup_db[base_db_url] }
      number_of_times = 4
      if ENV['PARALLEL'].to_i > 0
        number_of_times = ENV['PARALLEL'].to_i
      end
      number_of_times.times do |x|
        futures << Concurrent::Future.execute{ setup_db[base_db_url + "_#{x+1}"] }
      end

      futures.each(&:value)
    end
  end

end

def log_and_go
  yield
rescue ActiveRecord::StatementInvalid => e
  puts "Warning: #{e.class} #{e.message}".gsub("\n", ' ')
  nil
end
