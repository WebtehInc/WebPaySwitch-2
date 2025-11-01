module ApiAuthorization
  class TerminalResolver
    include Functional
    include ValidationRaisable

    def call authenticity_token
      terminal = Terminal.find_by_authenticity_token authenticity_token
      validation_error 'Terminal not found' unless terminal
      {
        secret: terminal.secret,
        terminal: terminal
      }
    end
  end
end
