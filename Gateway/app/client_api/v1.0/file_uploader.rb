module ClientApi::V10
  class FileUploader
    include Functional

    FILE_NAME_CHARS_WHITELIST = /[^A-Za-z0-9_.-]/

    CACHE_PATH = InfoSwitch.get_env 'CACHE_PATH', "#{InfoSwitch.root}/tmp/uploads/#{::InfoSwitch.env}/cache"
    FileUtils.mkdir_p CACHE_PATH

    ARCHIVE_PATH = InfoSwitch.get_env 'ARCHIVE_PATH', "#{InfoSwitch.root}/tmp/uploads/#{::InfoSwitch.env}/archive"
    FileUtils.mkdir_p ARCHIVE_PATH

    attr_accessor :response

    class PostProcess
      include Sidekiq::Worker
      sidekiq_options lock: :until_and_while_executing

      def perform fu_id, out_path
        fu = FileUpload[fu_id]
        in_path = fu.file_path
        out_path = out_path + ".gz"
        db_key_label = nil

        # 1st compress
        file_body = ActiveSupport::Gzip.compress(File.read(in_path))

        # 2nd encrypt where appropriate
        if fu.is_encrypted
          # QUESTION: Not using crypto_spec in this crypto?
          crypto = Gateway::Crypto.new
          file_body = crypto.encrypt(file_body)
          db_key_label = crypto.default_data_crypto_spec.key_label
        end

        # 3rd write
        File.write(out_path, file_body)

        # 4th log
        fu.update(
          status: 'processed',
          file_path: out_path,
          encryption_key: db_key_label
        )

        # 5th clean
        FileUtils.remove in_path
      end
    end

    def call authorization_header, scope_header, io
      @authorizer = ApiAuthorization::Authorizer[ApiHelper::JsonApi.new(http_authorization: authorization_header, raw: nil, path: nil), ApiAuthorization::TerminalResolver]
      @terminal = @authorizer[:terminal]
      @parsed_scope_header = parse_scope_header scope_header

      @terminal_id = @terminal.id
      @merchant_id = @terminal.merchant_id

      if @parsed_scope_header['TRANSACTION_ID']
        @transaction_id = Transaction.select(:id).where(terminal_id: @terminal_id, id: @parsed_scope_header['TRANSACTION_ID']).first.try(:id)
      end
      @file_name = @parsed_scope_header['FILE_NAME'].try(:gsub, FILE_NAME_CHARS_WHITELIST, '')
      @file_path = build_file_path(CACHE_PATH, @file_name)
      @to_be_encrypted = @parsed_scope_header['ENCRYPTION']

      File.open(@file_path, 'w') do |f_out|
        io.each do |data|
          f_out.write(data)
        end
      end

      @fu = FileUpload.create(
        merchant_id: @merchant_id,
        terminal_id: @terminal_id,
        transaction_id: @transaction_id,

        file_path: @file_path,
        original_file_name: @file_name,
        status: 'pending',
        is_encrypted: @to_be_encrypted,
        encryption_key: nil,
      )
      @response = {
        file_id: @fu.id,
        status: 'approved',
        encryption: @to_be_encrypted,
        transaction_id: @transaction_id,
        file_name: @file_name
      }

      PostProcess.perform_async @fu.id, build_file_path(ARCHIVE_PATH, @file_name)

      self
    end


    private

    def build_file_path root, file_name
      final_file_name = [
        @transaction_id,
        SecureRandom.uuid,
        file_name,
      ].compact.join('-')

      folder = [
        root,
        @merchant_id,
        @terminal_id
      ].compact.join('/')
      FileUtils.mkdir_p folder

      folder + "/" + final_file_name
    end

    def parse_scope_header scope_header
      Hash[
        scope_header.to_s.split(/ +/).map do |el|
          key, value = el.split(':')
          [key, value]
        end
      ]
    end

  end
end
