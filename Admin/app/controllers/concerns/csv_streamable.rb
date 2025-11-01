module CsvStreamable
  extend ActiveSupport::Concern

  included do
    helper_method :render_csv
  end

  def render_csv file_name, collection
    set_csv_headers file_name
    self.response_body = csv_lines collection
  end

  private

  def set_csv_headers file_name
    headers.delete("Content-Length")
    headers["Cache-Control"] = "no-cache"
    headers["Content-Type"] = "text/csv"
    headers["Content-Disposition"] = "attachment; filename=\"#{file_name}_#{Date.parse(Time.now.to_s).to_formatted_s}.csv\""
    headers["X-Accel-Buffering"] = "no"
    headers["Last-Modified"] = Time.zone.now.ctime.to_s
  end

  def csv_lines collection
    attrs_for_export = ["id", "merchant_id", "terminal_id", "terminal_acquiring_account_id", "acquirer_id", "batch_id", "direction", "transaction_type", "tid", "mid", "hashed_pan", "masked_pan", "cc_brand", "cc_issuer", "offline", "amount", "currency", "installments", "grace_period", "systan", "expiration_date", "approval_code", "response_code", "response_message", "reference_number", "status", "acq_tid", "acq_mid", "acq_transaction_type", "tacq_batch_id", "acq_systan", "acq_reference_number", "acq_amount", "acq_currency", "acq_response_code", "acq_response_message", "gateway", "dcc_performed", "currency_exchange_margin", "currency_exchange_rate", "client_created_at", "transmission_time", "time_spent", "custom_attributes_data", "db_key_label", "created_at", "updated_at", "acq_batch_id", "business_date", "client_application_version_id", "cardholder_authentication", "card_data_entry", "version"]

    Enumerator.new do |csv|
      csv << CSV.generate_line(attrs_for_export)
      collection.find_each do |transaction_archive|
        attrs = transaction_archive.hash_for_client_export timezone: current_admin_user.timezone

        csv_row = attrs.values_at(*attrs_for_export)
        csv << CSV.generate_line(csv_row)
      end
    end
  end
end
