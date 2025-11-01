module TransactionExport
  module Helpers

    require 'zip'

    extend ActiveSupport::Concern
    include Functional
    include Gateway::Helpers::IsoUtil

    attr_accessor :file, :file_name_base
    attr_reader :root, :exception, :options


    private

    def log_and_go options = {}
      rv = Event.log_and_go({acquirer_id: @acquirer.try(:id), acquirer_logid: @acquirer.try(:logid)}.merge(options)) do
        yield
      end
      @exception = rv if rv.is_a?(Event)

      rv
    end

    def encrypt_file *args
      GpgWrapper.encrypt_file *args
    end

    def decrypt_file *args
      GpgWrapper.decrypt_file *args
    end

    def write_to_file string, length
      if length
        raise "expected line '#{string}' length #{length}, got #{string.length}" unless string.length == length
      end

      file.write(string)
    end

    def D string
      InfoSwitch.log.info string
    end

    def compress_file_to_zip zip_file_path, file_path
      file_name = File.basename file_path

      Zip::File.open(zip_file_path, Zip::File::CREATE) do |zipfile|
        zipfile.add(file_name, file_path)
      end
      D "Compression complete for #{file_name}"
    end

    def path extension = nil, options = {}
      FileUtils.mkdir_p root

      rv = root + "/" + file_name_base
      rv += ".#{extension}" if extension

      all_files << rv
      permanent_files << rv if options[:permanent]

      rv
    end

    def all_files
      @all_files ||= []
    end

    def permanent_files
      @permanent_files ||= []
    end

  end
end
