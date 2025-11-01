class FileExchange < Sequel::Model

  def self.register direction, description, file_path, sql_query, status, options = {}
    raise "file already exists under this name" if file_exists?(file_path) and direction.to_s == 'export'

    sql_query = sql_query.sql if sql_query.respond_to?(:sql)
    options = options.symbolize_keys
    attributes = {
      direction: direction,
      description: description,
      file_path: file_path,
      file_name: File.basename(file_path),
      status: status,
      sql_query: sql_query,
      record_count: options.delete(:record_count)
    }
    DB.fetch(sql_query.to_s).first if InfoSwitch.development_system? # let it explode in development if this sql query is not a useful SQL query

    attributes.merge!(file_size: File.size(file_path)) if File.exists?(file_path)
    attributes.merge!(options)

    rv = create(attributes)

    rv
  end

  def self.find_by_file_name file_name, options = {}
    rv = FileExchange.where(file_name: file_name)
    rv.where(status: options[:status]) if options[:status]

    rv.last
  end

  def self.get_file_path
    n = 0
    begin
      raise "did you include the argument |n| in your file path?" if n > 100
      n += 1
      file_path = yield(n)
    end while file_exists?(file_path + '%', wildcard: true)

    {
      file_path: file_path,
      n: n
    }
  end

  def update_status status, options = {}
    raise "file under file_path #{file_path} does not exist" if !File.exists?(file_path) and status.to_s == 'exported'

    options = options.symbolize_keys
    direction = options.delete(:direction) || self.direction
    description = options.delete(:description) || self.description
    file_path = options.delete(:file_path) || self.file_path
    record_count = options.delete(:record_count) || self.record_count

    attributes = {
      direction: direction,
      description: description,
      file_path: file_path,
      file_name: File.basename(file_path),
      status: status,
      record_count: record_count,
      meta_data: options.to_json
    }
    attributes.merge!(file_size: File.size(file_path)) if File.exists?(file_path)

    update(attributes)

    self
  end

  def self.file_exists? file_path, options = {}
    if options[:wildcard]
      exclude(status: 'error').where(Sequel.like(:file_name, File.basename(file_path))).any?
    else
      exclude(status: 'error').where(file_name: File.basename(file_path)).any?
    end
  end

end
