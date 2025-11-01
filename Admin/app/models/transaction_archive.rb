# This table is completely identical Transaction table. Transactions are copied to Archive using sidekick job.
# see SequelExtension::CachedWrites::Enqueue and   SequelExtension::CachedWrites::Process
class TransactionArchive < ActiveRecord::Base
  # This is supported in Rails 6, we are using 5.2
  # connects_to database: { writing: :transaction_archive, reading: :transaction_archive }
  # until then:
  establish_connection ENV['ARCHIVE_DATABASE_URL'] ||
    "postgres://test_archive:test@#{ENV['POSTGRES_HOST'] || "127.0.0.1"}:5432/infoswitch_#{Rails.env}"

  belongs_to :terminal
  belongs_to :terminal_acquiring_account
  belongs_to :acquirer
  belongs_to :merchant
  belongs_to :client_application_version
  has_many :transaction_logs

  # not DCC etc
  scope :financial, lambda{ where.not(transaction_type: 'dcc') }

  scope :settlement, lambda {
    where(
      direction: 'response',
      transaction_type: ['purchase', 'refund', 'capture'],
      status: 'approved'
    )
  }

  scope :interesting_declines, lambda {
    financial.where(
      direction: 'response',
      status: 'declined',
      response_code: ['1050', '5000', '5001', '5002', '5003']
    )
  }

  scope :interesting_declines_12h, lambda {
    interesting_declines.where("created_at > ?", 12.hours.ago)
  }

  # http://joshfrankel.me/blog/constructing-a-sql-select-from-subquery-in-activerecord/
  scope :double_charge_candidates, lambda{
    unscoped.
    joins(<<-SQL
        JOIN transaction_archives AS t2 ON
          transaction_archives.terminal_id = t2.terminal_id AND
          transaction_archives.batch_id = t2.batch_id AND
          transaction_archives.id <> t2.id AND
          transaction_archives.amount = t2.amount AND
          --transactions.hashed_pan = t2.hashed_pan AND
          --ABS(transactions.systan - t2.systan) <= 4 AND
          transaction_archives.created_at - t2.created_at <= INTERVAL '00:05:00' AND
          transaction_archives.status = t2.status AND
          transaction_archives.direction = t2.direction
          SQL
         ).
    settlement
  }

  def self.searchable_json attribute
    ransacker attribute.to_sym do |parent|
      Arel::Nodes::InfixOperation.new('->>', parent.table[:custom_attributes_data], Arel::Nodes.build_quoted(attribute.to_s))
    end
  end

  searchable_json :installments
  searchable_json :dcc_performed
  searchable_json :offline


  # http://www.rigelgroupllc.com/blog/2014/09/14/working-with-complex-sql-statements/
  def self.from_exported_file file_exchange_id
    find_by_sql(
      <<-SQL
        WITH
          existing_scope AS (#{existing_scope_sql}),
          transactions_scoped AS (SELECT transactions.*
                                       FROM transactions
                                       INNER JOIN existing_scope ON existing_scope.id = transactions.id)

          #{FileExchange.find(file_exchange_id).sql_query.gsub('"transactions"', '"transactions_scoped"')}
      SQL
    )
  end

  # http://www.rigelgroupllc.com/blog/2014/09/14/working-with-complex-sql-statements/
  # but hacked with overriding "transactions"
  def self.from_exported_file2 file_exchange_id
    find_by_sql(
      <<-SQL
        WITH
          existing_scope AS (#{existing_scope_sql}),
          transactions AS (SELECT transactions.*
                                       FROM transactions
                                       INNER JOIN existing_scope ON existing_scope.id = transactions.id)

          #{FileExchange.find(file_exchange_id).sql_query}
    SQL
    )
  end

  def custom_attributes
    custom_attributes_data || {}
  end

  def amount_money
    @amount_money ||= Money.new(amount, currency_alpha)
  end

  def acq_amount_money
    @acq_amount_money ||= Money.new(acq_amount, acq_currency_alpha)
  end

  def currency_alpha
    Money::Currency.find_by_iso_numeric(currency)&.iso_code || 'N/A'
  end

  def acq_currency_alpha
    Money::Currency.find_by_iso_numeric(acq_currency)&.iso_code || 'N/A'
  end

  def to_s
    "#{id}: #{created_at}"
  end

  def hash_for_client_export(options = {})
    timezone = options.delete(:timezone) || 'UTC'

    attrs = self.attributes
    attrs.delete('db_key_label')

    update_attribute_value(attrs, 'hashed_pan'){|val| val[0, 5]}
    update_attribute_value(attrs, 'created_at'){|val| val.in_time_zone(timezone)}
    update_attribute_value(attrs, 'updated_at'){|val| val.in_time_zone(timezone)}
    update_attribute_value(attrs, 'client_created_at'){|val| val.in_time_zone(timezone)}
    update_attribute_value(attrs, 'transmission_time'){|val| val.in_time_zone(timezone)}
    update_attribute_value(attrs, 'custom_attributes_data'){|val| val.reject{|k, v| k.to_s.start_with?('encrypted_')}}

    attrs
  end

  ransacker :custom_attributes_data do
    Arel.sql("custom_attributes_data::text")
  end

  def self.ransackable_attributes(_auth_object = nil)
    self.new.attributes.keys
  end

  def self.ransackable_associations(_auth_object = nil)
    @ransackable_associations ||= reflect_on_all_associations.map { |a| a.name.to_s }
  end

  private

  def self.existing_scope_sql
    # have to do this to get the binds interpolated. remove any ordering and just grab the ID
    self.connection.unprepared_statement {self.reorder(nil).select("id").to_sql}
  end

  def update_attribute_value attrs, key
    rv = nil
    if attrs[key]
      rv = yield(attrs[key])
      attrs[key] = rv
    end

    rv
  end

end
