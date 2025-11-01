module ClientApi::V10
  class FileDownloader
    extend ClassFunctional
    include ValidationRaisable

    PUBLIC_FOLDERS = Dir[File.join(InfoSwitch.root, "modules/*/public")]

    FIXTURE = File.join(InfoSwitch.root, "modules/Heroku/public/foo/test file.txt")

    def self.mock_object options = {}
      terminal = options.delete(:terminal)
      authenticity_token = options.delete(:authenticity_token) || terminal.try(:authenticity_token) || Terminal::TEST_AUTHENTICITY_TOKEN
      new_file = options.delete(:new_file)

      file_md5  = Digest::MD5.hexdigest(File.read(FIXTURE))
      file_size = File.size(FIXTURE)

      rv = {
        authenticity_token: authenticity_token,
        random: SecureRandom.uuid,
        file_name: "test file.txt",
        resource: "foo-dir"
      }

      unless new_file
        rv.merge!(
          file_md5: file_md5,
          file_size: file_size
        )
      end

      rv.merge!(options)

      rv
    end

    def self.call roda, json
      terminal = json[:terminal]

      full_root_path = nil
      file_name = json[:file_name]
      file_md5 = json[:file_md5]
      file_size = json[:file_size]

      rv = FileStreamer::ErrorHandler.call(roda, terminal_id: terminal.id) do
        cav = terminal.client_application_version
        cav_downloads = cav.parameters['downloads'] || {}

        relative_root_path = cav_downloads[json[:resource]]

        full_root_path = ResolveSubPath[InfoSig.root, relative_root_path]
        validation_error("500/Server configuration error: wrong path on resource #{json[:resource]}") unless full_root_path
        matching_public_path = PUBLIC_FOLDERS.detect{|path| full_root_path.start_with?(path)} if full_root_path
        validation_error('403/Restricted file, this attempt has been logged') unless matching_public_path


        FileStreamer[
          roda,
          full_root_path, file_name, md5: file_md5, size: file_size,
          terminal_id: terminal.id
        ]
      end

    ensure
      response_for_show = {
        file_path: full_root_path,
        file_name: file_name,
        file_md5: file_md5,
        file_size: file_size
      }

      if roda.response.status != 200
        response_for_show[:message] = rv
      end

      InfoSig.log.info(
        domain:  self.to_s,
        request: json,
        response: response_for_show
      )
    end

  end
end
