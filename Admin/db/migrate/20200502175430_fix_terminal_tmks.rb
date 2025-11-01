class FixTerminalTmks < ActiveRecord::Migration[5.2]
  def up
    Terminal.find_in_batches do |terminals|
      ids = terminals.collect &:id
      ActiveRecord::Base.transaction do
        Terminal.where(id: ids).each do |t|
          tmk_key = t.key(:tmk)
          next if tmk_key

          next unless t.old_tmk_not_in_use.present? || t.old_tmk_kcv_not_in_use.present?

          tmk_key = TerminalKey.new
          tmk_key.attributes = {
            terminal_id: t.prefetch_pk!,
            merchant_id: t.merchant_id,
            kind: 'tmk',
            value: t.old_tmk_not_in_use,
            kcv: t.old_tmk_kcv_not_in_use
          }
          tmk_key.save!
          tmk_key
        end
      end
      printf "."
      puts
    end
  end

  def down
    puts "can't rollback this one up"
  end
end
