module TransactionExport
  class ApplyOptionsToScope
    extend ClassFunctional

    def self.call scope, options
      options = options.symbolize_keys
      last_hours = options[:last_hours].try(:to_f)
      created_at = options[:created_at]
      export_interval = options[:export_interval]
      time_zone = options[:time_zone] || InfoSwitch.time_zone
      acquirer_logid = options[:acquirer_logid]
      merchant_name = options[:merchant_name]
      acq_batch_id = options[:acq_batch_id]
      date = options[:date]
      days_ago = options[:days_ago]
      acq_rrns = options[:acq_rrns]

      # export interval in hours
      if export_interval
        t1_a, t2_a = export_interval.split(/ to /).map{|t_str| t_str.split(':')}

        t1_day = t1_a.shift.to_i
        t2_day = t2_a.shift.to_i

        t1_time_hash = Hash[[:hour, :minute, :second].zip(t1_a)]
        t2_time_hash = Hash[[:hour, :minute, :second].zip(t2_a)]

        t1 = t1_day.days.from_now.in_time_zone(time_zone).change(t1_time_hash)
        t2 = t2_day.days.from_now.in_time_zone(time_zone).change(t2_time_hash)

        created_at = t1...t2
      end

      if acquirer_logid
        acq = Acquirer.find_by_logid(acquirer_logid)

        # acquirer logid
        scope = scope.where( acquirer_id: acq.id )
      end

      # acq batch id
      scope = scope.where( acq_batch_id: acq_batch_id ) if acq_batch_id

      # merchant name
      scope = scope.where( merchant_id: Merchant.where(name: merchant_name).first.id ) if merchant_name
      # last hours
      scope = scope.where("created_at > ?", Time.now - (last_hours*60*60).to_i) if last_hours
      # created at range
      scope = scope.where(created_at: created_at) if created_at.is_a?(Range)
      # date
      if date || days_ago
        date = Date.parse(date) if date.is_a?(String)
        date = days_ago.days.ago if days_ago.is_a?(Integer)
        scope = scope.where(created_at: Time.new(date.year, date.month, date.day)...(Time.new(date.year, date.month, date.day)+1.day))
      end
      # transaction ACQ-RRNs
      scope = scope.where(acq_reference_number: acq_rrns) if acq_rrns.is_a?(Array)

      # raise error in tests
      raise "wiiiii :-D" if InfoSwitch.development_system? && options[:raise_exception]

      scope
    end
  end
end
