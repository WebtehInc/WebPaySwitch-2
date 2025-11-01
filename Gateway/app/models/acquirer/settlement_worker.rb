class Acquirer
  class SettlementWorker
    include Functional
    include Backgroundable
    sidekiq_options lock: :until_and_while_executing

    def call acquirer_logid, date_offset, file_export_worker_str = nil, file_export_time_str = nil
      InfoSwitch.log.info "Starting settlement for #{acquirer_logid}"

      acquirer = Acquirer.find_by_logid(acquirer_logid)
      new_business_date = nil
      new_business_date = date_offset.to_i.days.from_now if date_offset

      InfoSwitch.log.info "  * setting new business date to #{new_business_date.to_s}" if new_business_date
      acquirer.bump_business_date new_business_date

      settlement_file_cutover_time = Time.now
      if file_export_time_str
        settlement_file_cutover_time = resolve_next_time(file_export_time_str)
      end

      SettleAcquirer.perform_at(settlement_file_cutover_time,
        acquirer_logid, file_export_worker: file_export_worker_str
      )
    end

    def resolve_next_time str
      time_string, locality_string = str.split(/ +/)
      locality_string ||= InfoSwitch.time_zone
      zone_string = Time.now.in_time_zone(locality_string).zone
      rv = DateTime.strptime("#{time_string} #{zone_string}", '%H:%M %Z')

      if rv < 30.minutes.ago
        rv = rv.advance(days: 1)
      end

      rv
    end

  end
end
