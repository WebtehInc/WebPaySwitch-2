class InvalidTacqsReport
  include Functional

  def call options = {}
    f = options.delete(:stream) || STDOUT

    url_helpers = Rails.application.routes.url_helpers

    puts_csv = lambda do |csv|
      f << csv.map{|x| "\"#{x.to_s.gsub("\"", '')}\""}.join(',') + "\n"
    end

    header = ['ID', 'ACQUIRER', 'MERCHANT', 'TERMINAL', 'ERRORS', 'LAST CONFIGURED AT', 'URL']
    puts_csv[header]

    TerminalAcquiringAccount.where(status: 'active').find_each do |tacq|
      terminal = tacq.terminal

      next unless terminal.active?
      next if tacq.valid?

      acquirer = tacq.acquirer
      merchant = tacq.merchant

      error_messages = Hash[
        tacq.errors.messages.map do |attr, errors_ary|
          attr_value = tacq.send(attr)
          errors_ary = ["value:'#{attr_value}'"] + errors_ary
          [attr, errors_ary]
        end
      ]

      csv = [
        tacq.id,
        acquirer.logid,
        merchant.name,
        terminal.name,
        error_messages,
        terminal.last_configure_terminal_at,
        url_helpers.admin_terminal_acquiring_account_url(tacq.id, host: ENV['HOST_URL']),
      ]
      puts_csv[csv]
    end
  end

end
