class FileStreamer
  extend ClassFunctional
  include ValidationRaisable

  BUFFER_SIZE = 512*1024


  class MockResponse
    attr_writer :status
    delegate :[], :[]=, to: :headers
    def finish; end
    def status; @status ||= 200; end
    def headers; @headers ||= {}; end
  end

  class MockRoda
    def stream
      @stream ||= ""
      yield @stream if block_given?
      @stream
    end

    def response
      @response ||= MockResponse.new
    end
  end

  def self.call roda, root, file_name, options = {}
    response = roda.response

    ErrorHandler.call(roda, options.slice(:terminal_id, :merchant_id)) do

      exp_md5  = options[:md5].try(:downcase)
      exp_size = options[:size].try(:to_i)

      full_file_path = ResolveSubPath[root, file_name]

      validation_error('404/File not found') unless full_file_path

      act_md5  = Digest::MD5.file full_file_path
      act_size = File.size full_file_path
      response['Content-Digest'] = act_md5.hexdigest
      response['Content-Type'] = 'application/octet-stream'

      if exp_size && exp_md5
        validation_error('304/not modified') if act_md5 == exp_md5 && act_size == exp_size
      end

      # InfoSig.log.info(
      #   domain: self.to_s,
      #   file_name: file_name,
      #   full_file_path: full_file_path,
      #   file_size: act_size,
      #   file_md5:  act_md5
      # )

      roda.stream do |out|
        IO.foreach(full_file_path, BUFFER_SIZE) do |s|
          out << s
        end
      end

    end
  end

end
