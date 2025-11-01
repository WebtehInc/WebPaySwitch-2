class Terminal < Sequel::Model
  include Resolvable

  plugin :serialization, :json, :terminal_parameters

  one_to_many :terminal_acquiring_accounts
  one_to_many :terminal_keys
  many_to_one :acquirer
  many_to_one :merchant
  many_to_one :client_application_version, primary_key: :logid, key: :application_version

  one_to_many :transactions
  one_to_many :terminal_settlements
  one_to_many :terminal_acquirer_settlements


  TEST_AUTHENTICITY_TOKEN = Digest::SHA2.hexdigest 'wiii :D :D'
  TEST_TERMINAL_SECRET = 'Yaaay !'

  STATUSES = [ 'active', 'inactive' ]
  LOCATION_INDICATORS = ['merchant', 'off-merchant', 'cardholder', 'e-commerce']


  dataset_module do
    def active
      where(status: 'active')
    end

    def find_by_authenticity_token authenticity_token
      active.where(:authenticity_token => authenticity_token).last
    end

    def find_even_inactive_by_authenticity_token authenticity_token
      where(:authenticity_token => authenticity_token).last
    end
  end

  def to_s
    "'#{merchant&.name || 'UNKNOWN'}' #{authenticity_token}"
  end

  def save_changes_and_log options = {}
    except = [:last_configure_terminal_at, :last_settlement_at, :parameter_version_host, :created_at, :updated_at,
              :old_tmk_not_in_use, :old_tmk_kcv_not_in_use]
    AuditLog.save_changes_and_log(self, {except: except}.merge(options))
  end

  def terminal_parameters
    super || {}
  end

  def load_balancer_factory
    Gateway::Registry.trx_balancers.resolve(load_balancer)
  end

  def installment_options_factory
    Gateway::Registry.installment_options.resolve(installment_options)
  end

  def unsettled_transactions
    transactions_dataset.current_batch(self)
  end

  def active_terminal_acquiring_accounts
    terminal_acquiring_accounts_dataset.where(status: 'active')
  end

  def refresh_session_keys! options = {}
    call_and_reload{ Terminal::RefreshSessionKeys[self, options] }
  end

  def generate_temp_mac_key options = {}
    Terminal::GenerateTempMacKey[self, options]
  end

  def generate_tmk options = {}
    Terminal::GenerateTmk[self, options]
  end

  def self.create_mock(options = {})
    Terminal::CreateMock[options]
  end

  def settle! options = {}
    call_and_reload{ Terminal::SettleTerminal[self, options] }
  end

  def crypto
    @crypto ||= Gateway::Crypto.new
  end

  def ecommerce?
    location_indicator == 'e-commerce'
  end

  def get_active_tacq_for_acq_logid_with_link_check acq_logid
    terminal_acquiring_accounts.
      detect do |tacq|
        tacq.status == 'active' &&
          tacq.acquirer.logid == acq_logid &&
          tacq.acquirer.links.active?
      end
  end

  def get_active_tacq_for_acq_logid acq_logid
    terminal_acquiring_accounts.
      detect do |tacq|
      tacq.status == 'active' &&
        tacq.acquirer.logid == acq_logid
    end
  end

  def get_tacq_for_logid tacq_logid
    terminal_acquiring_accounts.
        detect do |tacq|
      tacq.logid == tacq_logid
    end
  end

  def get_active_tacq_for_logid tacq_logid
    tacq = get_tacq_for_logid(tacq_logid)
    return nil unless tacq
    if tacq.acquirer.links.active?
      tacq
    else
      nil
    end
  end

  def key kind
    kind = kind.to_s
    terminal_keys.find{|tkey| tkey.kind == kind}
  end

  def set_key kind, options = {}
    audit = options.delete(:audit)
    raise "calling #set_key will fail if the terminal is not saved" if new?

    # here we use an explicit data_set call to do set_key, this is because set_key is called relatively
    # rarely, yet when it's called it has a tendency to be called many times for different keys and
    # invalidate the association repeatedly
    new_key = terminal_keys_dataset.where(kind: kind.to_s).first || TerminalKey.new

    new_key.terminal_id = id
    new_key.merchant_id = merchant_id
    new_key.kind = kind
    new_key.set(options)

    if audit
      new_key.save_changes_and_log
    else
      new_key.save_changes
    end

    # Old me thought this might help, he was very wrong.
    #
    # necessary - funny things happen if this is not here, let's hope this doesn't bite
    # refresh
    #
    # This is better, it invalidates the terminal_keys association cache
    associations.delete(:terminal_keys)

    new_key
  end

  def with_client_tz timestamp
    return timestamp if ENV['CREATED_AT_FIX_BREAKOFF'] && timestamp && timestamp.to_i <= ENV['CREATED_AT_FIX_BREAKOFF'].to_i

    terminal_cav = client_application_version || terminal.client_application_version
    tz = terminal_cav.parameters.with_indifferent_access['tz'] || InfoSwitch.time_zone
    timestamp.in_time_zone(tz)
  end
end
