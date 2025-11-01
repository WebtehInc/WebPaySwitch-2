class RawMessage < Sequel::Model

  attr_accessor :clear

  def self.store_message label, t, msg
    rm = new
    rm.transaction_id = t.id
    rm.clear = msg
    rm.kind = label
    rm.db_key_label = t.crypto_spec.to_s
    rm.encrypted = rm.crypto.encrypt(Zlib::Deflate.deflate(rm.clear, Zlib::BEST_COMPRESSION), key: rm.db_key_label) if rm.clear

    rm.save_changes
    rm
  end

  def self.retrieve_last_message t, label
    msg = where(transaction_id: t.id, kind: label.to_s).last
    unless msg
      # Remove following 2 lines when https://github.com/info-sig/InfoSwitch/issues/275 is resolved,
      # they're a fallback to old behavior in case we didn't find the result where we expected it
      t = t.request if t.direction == 'response'
      msg = where(transaction_id: t.id, kind: label.to_s).last
      return nil unless msg
    end

    msg
  end

  def self.retrieve_last_iso_message t, label
    rm = retrieve_last_message t, label
    return nil unless rm
    Gateway::Helpers::IsoMsg.from_json(rm.clear)
  end

  def clear # rubocop:disable Lint/DuplicateMethods
    @clear ||= begin
      if encrypted
        decrypted = crypto.decrypt(encrypted, key: db_key_label)
        Zlib::Inflate.inflate(decrypted)
      end
    end
  end

  def crypto
    @crypto ||= Gateway::Crypto.new
  end

end
