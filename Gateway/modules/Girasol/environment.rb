InfoSwitch.log.info "Loading Girasol modules..."

module Girasol

  GIRASOL_SFTP = "ssh://test-scp@test/Girasol/"
  PGP_KEY = TransactionExport::KeySpec.from_env 'GIRASOL_PGP_KEY', "#{InfoSwitch.root}/doc/PGP/test.asc:Test Bank:#{InfoSwitch.root}/doc/PGP/test.key:test"

  WEBPAY_AUTHENTICITY_TOKEN = InfoSwitch.get_env 'GIRASOL_WEBPAY_AUTHENTICITY_TOKEN', '518a0e43ccc26b8ab87ac412598c25ca3ac0eb3f75ab4eced9f5308b49442c83156efe7ee5ec5b59647e5ace1ccde5cc13525cf954ab1789c195fcdd4d743051'
  WEBPAY_SECRET = InfoSwitch.get_env 'GIRASOL_WEBPAY_SECRET', 'f1ce0db0f0d26d1a533401ce02cb5431f26ef0ff6cbc0c5393cab027767abe27b3ad241154499a08552f893f833fa598021234ba7cf3eca690fe62fcdd54d76c'

  DEFAULT_ACQUIRER_LOGID = InfoSwitch.get_env 'GIRASOL_DEFAULT_ACQUIRER_LOGID', 'xml-sim'

  def host
    InfoSwitch.get_env 'GIRASOL_GATEWAY_URL', 'https://test-webpay.girasolbank.com/jsecmodule'
  end

  extend self
end

require_relative "routes"
require_relative "base_girasol"
InfoSwitch.require_files "./modules/Girasol/load_balancers/*.rb"
InfoSwitch.require_files "./modules/Girasol/lib/**/*.rb"
InfoSwitch.require_files "./modules/Girasol/gateways/*.rb"
InfoSwitch.require_files "./modules/Girasol/file_exchanges/*.rb"
InfoSwitch.require_files "./modules/Girasol/file_exchanges/iab/*.rb"
