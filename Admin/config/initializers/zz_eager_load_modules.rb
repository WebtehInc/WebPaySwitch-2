# Common:
Dir["#{::Rails.root}/lib/common/**/*.rb"].sort.each {|file| require file }

# Others:
Dir["#{::Rails.root}/modules/*/lib/**/*.rb"].sort.each {|file| require file }
