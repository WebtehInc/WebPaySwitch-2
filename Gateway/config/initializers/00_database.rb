require 'sequel/connection_pool/threaded'
host = ENV['POSTGRES_HOST'] || "127.0.0.1"

DB = Sequel.connect(ENV['DATABASE_URL'] || "postgres://test:test@#{host}:5432/infoswitch_#{RACK_ENV}")

Sequel.extension :core_extensions
Sequel.extension :pg_json
Sequel.extension :pg_json_ops

DB.extension(:pagination)
DB.extension(:connection_validator)

# FIXME: -1 means that connections will be validated every time, which avoids errors
# when databases are restarted and connections are killed.  This has a performance
# penalty, so consider increasing this timeout if building a frequently accessed service.
DB.pool.connection_validation_timeout = 30

Sequel::Model.plugin :timestamps, update_on_create: true
Sequel.default_timezone = :utc

DB.loggers << Logger.new($stdout) if ENV['SQL_LOGGING']

# TransactionArchive database setup, we might connect this to some other database in the future
DB_ARCHIVE = Sequel.connect(ENV['ARCHIVE_DATABASE_URL'] || "postgres://test_archive:test@#{host}:5432/infoswitch_#{RACK_ENV}",
   log_connection_info: true,
   log_warn_duration: 1
)

# DB_ARCHIVE.extension(:pagination)
DB_ARCHIVE.extension(:connection_validator)
DB_ARCHIVE.pool.connection_validation_timeout = 10

DB_ARCHIVE.loggers << Logger.new($stdout) if ENV['SQL_LOGGING']
