module ClientApi::V10

  class ClientApi::V10::ConfigureTerminal < ClientApi::V10::Base

    # ClientApi::V10::ConfigureTerminal.call(ClientApi::V10::ConfigureTerminal.mock_object)

    class Request < ClientApi::V10::Base::Request
      attribute? :version, Types::String
      attribute? :key_format, Types::String
      attribute? :profile, Types::String
    end

    attr_accessor :session_keys

    def self.mock_object terminal = nil, options = {}
      terminal = terminal || Terminal.find_by_authenticity_token(Terminal::TEST_AUTHENTICITY_TOKEN)
      mock = {
        authenticity_token: terminal.authenticity_token,
        terminal: terminal,
        application_version: '1.0 Blue Penguin',
        random: SecureRandom.base64,
        version: 0
      }.
          merge(options)

      mock
    end

    def prepare
      ctx.transaction_type = 'configure-terminal'
      super
    end

    def commit
      super
      set_new_terminal_parameters

      terminal_tz = terminal.client_application_version.parameters.with_indifferent_access['tz'] || InfoSwitch.time_zone
      ctx.response = {
        version: terminal.parameter_version_host,
        terminal_parameters: terminal.terminal_parameters,
        server_time: Time.now.in_time_zone(terminal_tz) # localized time on POS time zone
      }

      self.ctx = AppCallback::RunAll[ctx, callback: 'commit']

      terminal.save_changes
    end


    private

    def set_new_terminal_parameters
      new_parameters = terminal.terminal_parameters.clone

      if client_application_version.status == 'deprecated'
        new_parameters['should_upgrade'] = true
      elsif client_application_version.status == 'active'
        new_parameters.delete('should_upgrade')
      end

      terminal.set(
        terminal_parameters: new_parameters,
        parameter_version_terminal: terminal.parameter_version_host,
        last_configure_terminal_at: Time.now,
      )
    end

  end

end
