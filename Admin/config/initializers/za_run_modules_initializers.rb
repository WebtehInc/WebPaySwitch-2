# load initializers in alphabetical order
Dir["#{::Rails.root}/modules/*/config/initializers/*.rb"].sort.each {|file| require file }
