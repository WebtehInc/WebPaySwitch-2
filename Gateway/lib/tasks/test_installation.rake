desc "tries to access redis, jsecmodule etc"
task :installation_test => :environment do
  puts "* run AppStatus#status"
  rv = InfoSwitch::AppStatus.call
  if rv[:status] == 'OK'
    puts "  * OK"
  else
    puts "  * NOK"
    puts "  * #{JSON.pretty_generate(rv).gsub(/\n/, "\n    ")}"
  end

  puts "* test redis"
  Acquirer.last.links.active_links
  puts "  * OK"

  puts "* test crypto"
  crypto = Gateway::Crypto.new
  puts crypto.decrypt(crypto.encrypt('  * OK, encryption'))
  crypto.generate_session_keys key: Gateway::Crypto.default_tmk_key_label
  puts "  * OK, key generation"

  puts "* test GPG1"
  gpgme = ENV['GPGME_ENGINE_PATH'] || "/usr/bin/gpg"
  gpgme_version = `#{gpgme} --version`
  raise("should be gpg version 1") unless gpgme_version =~ /gpg \(GnuPG\) 1\./
  puts "  * OK"

end
