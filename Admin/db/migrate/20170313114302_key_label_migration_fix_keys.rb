class KeyLabelMigrationFixKeys < ActiveRecord::Migration
  def up
    terminals = Terminal.where(tmk: nil)
    puts "Fixing #{terminals.count} terminals"

    terminals.find_each do |t|
      ActiveRecord::Base.transaction do
        t.tmk = [t.backup_tmk_label, t.backup_tmk_value].compact.join(":")
        t.save(validate: false)

        t.terminal_keys.each do |key|
          key.value = [t.tmk, key.backup_value].compact.join(":")
          key.save(validate: false)
        end

        printf "."
      end
    end

    puts
    puts "DONE"
  end

  def down
    puts "nothing to do"
  end
end
