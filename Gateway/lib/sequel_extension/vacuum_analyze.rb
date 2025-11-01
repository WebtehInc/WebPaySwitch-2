module SequelExtension
  class VacuumAnalyze
    include Functional
    include Backgroundable
    sidekiq_options lock: :until_and_while_executing

    def call
      {
        db: DB['VACUUM ANALYZE'].all,
        db_archive: DB_ARCHIVE['VACUUM ANALYZE'].all
      }
    end
  end
end
