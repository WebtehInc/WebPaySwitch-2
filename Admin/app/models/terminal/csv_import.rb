class Terminal
  class CsvImport
    include Functional

    def call csv_data
      ActiveRecord::CsvImport['Terminal', csv_data,
        max_element_size: 1000, max_count: 1000,
        primary_key: :authenticity_token
      ]
    end

  end
end
