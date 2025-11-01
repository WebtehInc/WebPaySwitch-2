class FixTerminalAcquiringAccountLogids < ActiveRecord::Migration[5.0]
  def up
    scope = TerminalAcquiringAccount.includes(:acquirer).where(logid: nil)
    scope.find_in_batches do |batch|
      ActiveRecord::Base.transaction do
        batch.each do |tacq|
          acquirer_logid = tacq.acquirer&.logid.to_s
          if tacq.status == 'inactive'
            tacq_logid = "#{acquirer_logid}-#{SecureRandom.hex(6)}"
          else
            tacq_logid = acquirer_logid
          end

          tacq.update(
            logid: tacq_logid
          )
          tacq.save(validate: false)

          puts "#{tacq.terminal_id}/#{tacq.id} status: #{tacq.status} => logid: #{tacq_logid}"
        end
      end
    end
  end

  def down
    puts "nothing to do, skipping...."
  end
end
