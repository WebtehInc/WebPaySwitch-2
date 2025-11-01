# FIXME: Sequel gets stuck in the middle of the tests if use rollback with
# secondary database
class TransactionArchive < Sequel::Model(DB_ARCHIVE[:transaction_archives])
  def to_s
    "#{values[:id]}: #{values[:created_at]}"
  end
end
