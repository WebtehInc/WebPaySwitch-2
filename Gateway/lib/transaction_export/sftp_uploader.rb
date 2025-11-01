module TransactionExport
  class SftpUploader < TransactionExport::Worker

    attr_reader :file_name

    def self.register_upload_target target, uri
      sftp_upload_targets[target] = uri
    end

    def self.resolve_upload_target target
      rv = sftp_upload_targets[target] || raise("upload target #{target} is not defined")

      if InfoSwitch.env == :test
        rv.port = rv.user = nil
        rv.path = "//" + $temp_upload_path + "/" + rv.path if $temp_upload_path and !rv.path.include?($temp_upload_path)
        # binding.pry
        FileUtils.mkdir_p rv.path
        rv.host = 'localhost'
      end

      rv
    end

    def call file_path, target
      @file_name = File.basename(file_path)
      InfoSwitch.log.info "UPLOADING #{file_path} => [#{target}]"

      uri = self.class.resolve_upload_target(target)
      remote_path = uri.path.gsub(/^\//, '')  # strip the leading /, use // if you want to reference a path from root
      remote_path += '/' unless remote_path[-1] == '/'

      InfoSwitch.log.info "  uri: #{uri.to_s}, host: #{uri.host}, user: #{uri.user}, remote_path: #{remote_path}"

      sftp_opts = {}
      # sftp_opts.merge!(verbose: :debug)
      sftp_opts.merge!(password: uri.password) if uri.password.present?

      InfoSwitch.log.info " upload starting with opts #{sftp_opts}...."
      Net::SSH.start(uri.host, uri.user, sftp_opts) do |ssh|
        ssh.sftp.upload!(file_path, remote_path + File.basename(file_path))
      end
      InfoSwitch.log.info "  removing file"
      FileUtils.rm file_path
      InfoSwitch.log.info "  DONE"
      file_exchange.update(status: 'sent')
    end


    private

    def file_exchange
      @file_exchange ||= FileExchange.find_by_file_name(file_name, status: 'exported') || InfoSwitch.log.warn("can't find file name #{file_name}")
    end

    def self.sftp_upload_targets
      @sftp_upload_targets ||= {}
    end

  end
end
