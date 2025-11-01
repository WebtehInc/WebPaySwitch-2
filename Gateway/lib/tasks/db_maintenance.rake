namespace :db do

  desc "DB maintenance tasks, safe-ish to do under load"
  task :safe_maintenance => :environment do
    DB['VACUUM ANALYZE VERBOSE'].all
  end

  desc "Sync-up TransactionArchives"
  task :sync_up_trx_archives => :environment do
    max_archive_id = (TransactionArchive.max(:id) || 0) - 1000
    max_archive_id = max_archive_id > 0 ? max_archive_id : 0

    trx_count = Transaction.count
    trx_archive_count = TransactionArchive.count
    puts "Transaction count: #{trx_count}  TransactionArchive count: #{trx_archive_count}   diff: #{trx_count-trx_archive_count}"

    puts "Syncing transactions with ID over #{max_archive_id}"
    count = Transaction.where(id: max_archive_id..).queue_for_archiving

    puts "Enqueued: #{count}"
  end

  task :sync_reversed_transactions do
    # Find date of the last Transaction Archive with status "reversed"
    # go from that date until today search Transactions with status "reversed" and push redis sync
    DatabaseUtils::SyncReversedTransactions[]

  end
end
