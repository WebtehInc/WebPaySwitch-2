class Terminal
  class TotalsDifferences
    extend ClassFunctional
    def self.call t1, t2
      rv = []
      t1 = t1.stringify_keys
      t2 = t2.stringify_keys

      t1.each do |k, v|
        if t2[k]
          rv << "#{k} mismatch: #{t1[k]} vs #{t2[k]}" if t1[k] != t2[k]
        end
      end
      return rv.join(", ") if rv.present?

      nil
    end
  end
end
