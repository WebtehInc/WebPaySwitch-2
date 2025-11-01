module ActiveRecord
  class CsvImport
    include Functional
    include ValidationRaisable

    def call model_name, csv_data, options = {}
      primary_keys = options.delete(:primary_key) || raise(ArgumentError.new(':primary_key argument is missing'))
      max_element_size = options.delete(:element_size) || 3000
      max_count = options.delete(:max_count) || 1000

      header_validator = options.delete(:header_validator)

      before_find = options.delete(:before_find)
      record_validator = options.delete(:record_validator)
      before_save = options.delete(:before_save)

      primary_keys = [primary_keys] unless primary_keys.is_a?(Array)
      primary_keys.map!(&:to_s)

      csv_data = StringIO.new(csv_data.clone) if csv_data.is_a?(String)

      if csv_data.size > max_element_size*max_count
        validation_error("File must be smaller than #{max_element_size*max_count/1024} kbytes and it must contain less than #{max_count} records")
      end

      csv_file = csv_data.read
      model = model_name.constantize

      created = updated = line_no = 0
      csv_header = nil

      model.transaction do
        CSV.parse(csv_file) do |row|
          unless csv_header
            csv_header = row
            header_validator&.call(self, csv_header)
            next
          end

          line_no += 1
          validation_error('File must be less than 1000 records long') if line_no > 1000

          attrs = HashWithIndifferentAccess[csv_header.zip(row)]

          before_find&.call(self, attrs)

          missing_primary_keys = primary_keys.filter{|k| attrs[k].blank?}
          missing_primary_keys&.empty? || validation_error("#{missing_primary_keys} not defined on record")

          primary_keys_scope = HashWithIndifferentAccess[primary_keys.map{ |k| [k, attrs[k]] }]

          candidates_count = model.where(primary_keys_scope).count
          if candidates_count > 1
            validation_error("Primary key #{primary_keys} is not unique for this record, got #{candidates_count} possible candidates")
          end
          obj = model.where(primary_keys_scope).last

          if obj
            updated += 1
          else
            obj = model.new
            created += 1
          end

          record_validator&.call(self, obj, attrs)

          attrs.each do |k, v|
            obj.send("#{k}=", v) if obj.respond_to?("#{k}=")
          end

          before_save&.call(self, obj, attrs)

          obj.save!
        end
      end

      {
        status: 'success',
        message: "#{line_no} records imported successfully, created: #{created} updated: #{updated}"
      }
    rescue Exception => e
      event = Event.exception(e)

      {
        status: 'error',
        message: "Line #{line_no}: #{e.class} #{e.message}, logged under event id #{event.id}"
      }
    end

  end
end
