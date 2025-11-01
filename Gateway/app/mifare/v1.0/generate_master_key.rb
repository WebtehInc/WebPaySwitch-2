module Mifare::V10
  class GenerateMasterKey
    include Functional

    attr_accessor :rv, :request
    attr_accessor :terminal

    delegate :id, to: :terminal, allow_nil: true, prefix: true

    def self.mock_object attrs = {}
      authenticity_token = attrs.delete(:authenticity_token) || Terminal::TEST_AUTHENTICITY_TOKEN

      {
        authenticity_token: authenticity_token,
        random: SecureRandom.base64
      }
    end

    def call request
      @rv = {}
      @request = request
      @terminal = request[:terminal]
      return error_response('Terminal not found') unless terminal

      terminal_data_key = terminal.key(:data).try(:value)
      return error_response('Terminal session keys not found, execute configure-terminal') unless terminal_data_key

      crypto = Gateway::Crypto.new

      keys = crypto.generate_mifare_master_key key: terminal_data_key
      rv = {
        cmk_host: keys[:our],
        cmk_pos: keys[:their],
        cmk_kcv: keys[:kcv],
        status: 'success'
      }

      rv
    rescue Exception => e
      Event.exception(e, terminal_id: terminal_id)
      return error_response("#{e.class}: #{e.message}")
    end



    private

    def error_response msg
      {:error => msg, status: 'error'}
    end

  end
end
