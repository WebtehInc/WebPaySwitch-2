class Transaction < Sequel::Model
  Transaction.plugin :hook_class_methods

  include Resolvable
  TRANSACTION_TIMEOUT = 35
  SYSTAN_TIMEOUT = 24 * 60 * 60 # 1 day

  # NOTE: if you change this, look around the code for same-named constants
  SETTLEMENT_TRANSACTION_TYPES = [:authorize, :purchase, :capture, :refund, :void, :direct_payment].map(&:to_s)
  SETTLEMENT_ACQ_TRANSACTION_TYPES = [
    :authorize, :authorize_rev, :purchase, :purchase_rev, :capture, :capture_rev, :refund, :refund_rev,
    :direct_payment, :direct_payment_rev
  ].map(&:to_s)
  ENCRYPTED_FIELDS = [:encrypted_pan, :encrypted_emv_data, :encrypted_funding_pan]

  many_to_one :acquirer
  many_to_one :merchant
  many_to_one :terminal
  many_to_one :terminal_acquiring_account
  one_to_many :raw_messages

  # ====================== BEGIN: custom attributes ===========================
  require_relative 'transaction/custom_attributes'
  attr_writer :custom_attributes
  delegate_attributes *(CustomAttributes.attributes-columns), to: :custom_attributes
  delegate :set, to: :custom_attributes, prefix: true

  CustomAttributes.overlapping_with_columns.each do |attribute|
    define_method(attribute) do
      super() || custom_attributes.send(attribute)
    end
  end
  # ====================== END:   custom attributes ===========================

  delegate :request, :response, :approved_authorization_or_purchase_response,
    to: :history

  delegate :with_client_tz, to: :transaction_terminal

  before_save(:increment_version)

  dataset_module do
    def trace_trxs(*fields)
      order(:id).all.each do |t|
        rv = [t.id, t.transaction_type, t.amount, t.status]
        rv += fields.map{|field| "#{field}=#{t.send(field)}"}

        puts rv.join(" \t")
      end
      nil
    end

    def current_batch(terminal)
      where(direction: 'response', status: 'approved').
        where(terminal_id: terminal.id, batch_id: terminal.batch_id)
    end

    # Queue Transactions to sidekiq for Archiving (saving to TransactionAcrhive)
    # this is a helper method meant to be used from console
    def queue_for_archiving
      idx = 0

      # Use cursor code translates to:
      # DECLARE "sequel_cursor" NO SCROLL CURSOR WITHOUT HOLD FOR SELECT * FROM "transactions" WHERE ("id" >= 8) ORDER BY "id"
      use_cursor(:rows_per_fetch=>1000).order(:id).each do |t|
        idx += 1
        t.redis_archive_push skip_flush_to_db: true
      end
      Transaction.async_flush_to_db

      idx
    end
  end

  def self.mark_reversed! terminal_id, original_systan, options = {}
    Transaction::MarkReversed[terminal_id, original_systan, options]
  end

  def self.build_settlement_totals(scope, options = {})
    Transaction::SettlementTotals[scope, options]
  end

  def decrypted_sensitive_data
    @decrypted_sensitive_data ||= Transaction::DecryptSensitiveData[self, crypto: crypto]
  end

  # do this on callback?
  def persist_custom_data!
    self.custom_attributes_data = custom_attributes.to_json(compact: true)
  end

  def pan
    decrypted_sensitive_data[:pan]
  end

  def set_encrypted_sensitive_data attributes
    @decrypted_sensitive_data = attributes

    pan = attributes[:pan].to_s
    funding_pan = attributes[:funding_pan].to_s

    self.created_at ||= Time.now

    crypto_spec.dukptd_ksn = crypto.string_to_ksn(created_at.to_i)
    encrypted_values = self.class.encrypt_sensitive_data crypto_spec.to_s, attributes
    set(
      masked_pan: pan.to_s.length > 10 ? pan[0...6] + "-xxx-xxx-" + pan[-4..-1] : nil,
      hashed_pan: crypto.digest(pan),
      db_key_label: crypto_spec.to_s,
    )

    custom_attributes_set(
      db_key_label: crypto_spec.to_s,
      encrypted_emv_data: encrypted_values[:encrypted_emv_data],
      encrypted_pan: encrypted_values[:encrypted_pan],
    )

    if funding_pan.present?
      custom_attributes_set(
        encrypted_funding_pan: encrypted_values[:encrypted_funding_pan],
        masked_funding_pan: funding_pan.to_s.length > 10 ? funding_pan[0...6] + "-xxx-xxx-" + funding_pan[-4..-1] : nil
      )
    end
  end

  def self.encrypt_sensitive_data key_spec, attributes
    Transaction::EncryptSensitiveData[key_spec, attributes]
  end

  # default is to move to the last active batch unless tacq_batch_id argument is given in options
  def self.move_rrn_group_to_new_tacq_batch rrn, options = {}
    Transaction::MoveRrnGroupToNewAcquirerBatch[rrn, options]
  end

  def custom_attributes
    @custom_attributes ||= CustomAttributes.new JSON.parse(custom_attributes_data || '{}').symbolize_keys
  end

  def history
    @history ||= OrderHistory.new(self)
  end

  def gateway_factory ctx
    # this can produce errors if gateway is nil, see #652
    unless gateway
      InfoSwitch.log.error "Can't resolve empty gateway in #{self.inspect}"
    end
    Gateway::Registry.gateways.resolve(gateway).new(ctx)
  end

  def version
    super || 0
  end

  def transaction_terminal
    terminal
  end

  dataset_module do
    # WARNING: DO NOT USE THIS ON DATASET ABOVE 1.000 - rewrite to use_cursor!
    def push_to_archive
      use_cursor(rows_per_fetch: 1000).each{|t| t.redis_archive_push(skip_flush_to_db: true)}
      Transaction.async_flush_to_db perform_in: 1.second
    end
  end

  def redis_archive_push options = {}
    skip_flush_to_db = options.delete(:skip_flush_to_db)
    unless self.id
      raise "Transaction doesn't have id, can't replicate it to TransactionArchive"
    end
    SequelExtension::CachedWrites::Enqueue["Transaction::Record", self.values.with_indifferent_access]
    self.class.async_flush_to_db perform_in: 1.second unless skip_flush_to_db
  end

  def self.flush_to_db!
    SequelExtension::CachedWrites::Process["Transaction::Record", "TransactionArchive"]
  end

  def self.async_flush_to_db options = {}
    perform_in = options.delete(:perform_in)
    method = :perform_async
    args = ["Transaction::Record", "TransactionArchive"]

    if perform_in
      method = :perform_in
      args = [perform_in] + args
    end

    SequelExtension::CachedWrites::Process.send(method, *args)
  end

  # return key no matter if we have old key label in the database (string) or new key (object)
  def crypto_spec
    return @crypto_spec if @crypto_spec

    if db_key_label
      @crypto_spec = Gateway::CryptoSpec[db_key_label]
    else
      @crypto_spec = crypto.default_data_crypto_spec.clone
    end

    @crypto_spec
  end

  private

  def crypto
    @crypto ||= Gateway::Crypto.new
  end

  def increment_version
    self.version += 1
  end

end
