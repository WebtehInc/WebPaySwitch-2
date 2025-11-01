class UpdateExportedFileExchangesToSent < ActiveRecord::Migration
  def up
    count = FileExchange.where(status: 'exported').update_all(status: 'sent')
    puts "Updated #{count} exported file exchange records to sent, hopefully all have been sent by now"

    count = FileExchange.where(status: 'pending').where(created_at: 10.years.ago..1.day.ago).update_all(status: 'error')
    puts "Updated #{count} exported file pending records to error, hopefully none are really pending atm"
  end

  def down
    puts "nothing to do"
  end
end
