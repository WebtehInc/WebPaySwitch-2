class TerminalAcquiringAccount
  class CsvImport
    include Functional

    def call csv_data
      before_find = lambda do |ctx, attrs|
        attrs[:terminal_id] = Terminal.where(authenticity_token: attrs[:terminal_authenticity_token]).pluck(:id).first ||
          ctx.validation_error("invalid terminal_authenticity_token: '#{attrs[:terminal_authenticity_token]}'")
      end

      before_save = lambda do |ctx, tacq, attrs|
        acquirer_logid = attrs.delete(:acquirer_logid)
        tacq.merchant_id = tacq.terminal.merchant_id
        tacq.acquirer_id = Acquirer.where(logid: acquirer_logid).pluck(:id).first ||
          ctx.validation_error("invalid acquirer_logid: '#{acquirer_logid}'")
      end

      ActiveRecord::CsvImport['TerminalAcquiringAccount', csv_data,
        max_element_size: 1000, max_count: 1000,
        primary_key: [:terminal_id, :logid],
        before_save: before_save,
        before_find: before_find
      ]
    end

  end
end
