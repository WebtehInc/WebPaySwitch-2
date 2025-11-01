module SequelExtension
  class LogRecord
    extend ClassFunctional

    # this may seem superflous - but if we need to change this thing, we don't want to hunt it through the entire
    # codebase
    def self.call header, record, options = {}
      header = [header] unless header.is_a?(Array)
      record_opts = options
      record_type = record_h = nil

      if record.is_a?(Hash)
        record_type = options[:type] || raise(ArgumentError.new('when supplying a hash, you must supply the record type explicitly'))
        record_h = record
      else
        record_type = record.class
        record_h = {"a" => record.values}
      end

      (header + [ record_type, record_h.to_json, record_opts.to_json ]).
        compact.
        join('||')
    end

  end
end
