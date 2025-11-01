class Transaction
  class SettlementTotals
    extend ClassFunctional

    def self.call scope, options = {}
      transaction_type_column = options.delete(:transaction_type_column) || :transaction_type
      transaction_types = options.delete(:transaction_types) || Transaction::SETTLEMENT_TRANSACTION_TYPES

      # result set
      rs = scope.
        where(status: 'approved', direction: 'response').where(transaction_type_column => transaction_types).
        group(transaction_type_column).
        select{ |o| [ Sequel.lit(transaction_type_column.to_s).as(:transaction_type), o.sum(o.amount), o.count(1) ] }

      # result value
      rv = rs.all.inject([]) do |sum, t|
        sum += [[ "#{t[:transaction_type]}_amount", t[:sum]], ["#{t[:transaction_type]}_count", t[:count]]]
      end

      # return as a hash
      HashWithIndifferentAccess[rv]
    end

  end
end
