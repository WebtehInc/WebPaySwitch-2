module Girasol
  class BaseGirasol < Gateway::BaseGateway

    def host
      Girasol.host
    end

  end

  TransactionExport::SftpUploader.register_upload_target 'girasol-encrypted', URI.parse(InfoSwitch.get_env('VIDANOVA_SFTP', Girasol::GIRASOL_SFTP) + "/archive/")
  TransactionExport::SftpUploader.register_upload_target 'girasol-decrypted', URI.parse(InfoSwitch.get_env('VIDANOVA_SFTP', Girasol::GIRASOL_SFTP) + "/decrypted/") if InfoSwitch.development_system?

end

# Gateway.extend_gateways({
#   'Girasol::VidanovaPos'     => { class: 'Girasol::VidanovaPos' },
#   'Girasol::VidanovaFdmsPos' => { class: 'Girasol::VidanovaFdmsPos' }
# })
#
# Gateway.extend_dcc_providers({
# })
#
# Gateway.extend_trx_load_balancers(
#   'Girasol::WebpayPos' => { class: 'Girasol::WebpayPosBalancer' }
# )
