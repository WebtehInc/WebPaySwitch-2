namespace :one_shot do

  desc "Find invalid TAQs"
  task :find_invalid_tacqs => :environment do
    report_path = "log/invalid_tacqs_report.csv"
    puts "Outputing results to #{report_path}"

    File.open(report_path, 'wb') do |f|
      InvalidTacqsReport[stream: f]
    end
  end

  task :fix_terminal_acquiring_account_logids_and_merchant_ids => :environment do
    scope = TerminalAcquiringAccount.includes(:acquirer, :terminal).where("(logid is null) or (merchant_id is null)")
    scope.find_in_batches do |batch|
      ActiveRecord::Base.transaction do
        batch.each do |tacq|
          acquirer_logid = tacq.acquirer.logid
          merchant_id = tacq.terminal.merchant_id

          if tacq.status == 'inactive'
            tacq_logid = "#{acquirer_logid}-#{SecureRandom.hex(6)}"
          else
            tacq_logid = acquirer_logid
          end

          tacq.logid ||= tacq_logid
          tacq.merchant_id ||= merchant_id

          tacq.save(validate: false)

          puts "#{tacq.terminal_id}/#{tacq.id} status: #{tacq.status} => logid: #{tacq_logid} merchant_id: #{merchant_id}"
        end
      end
    end
  end

end
