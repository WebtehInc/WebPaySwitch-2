if ENV['GPGME_ENGINE_PATH']
  gpgme_home = ENV['GNUPGHOME'] || ENV['HOME'] + "/.gnupg"
  GPGME::Engine.set_info GPGME::PROTOCOL_OpenPGP, ENV['GPGME_ENGINE_PATH'], gpgme_home
end
