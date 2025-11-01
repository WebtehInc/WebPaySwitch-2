class TerminalAcquiringAccount < Sequel::Model
  include Resolvable

  many_to_one :acquirer
  many_to_one :terminal
  many_to_one :merchant
  one_to_many :terminal_acquirer_settlements

  delegate :logid, :gateway, :dcc_provider, :batch_id, to: :acquirer, prefix: true, allow_nil: true

  class FailedSettlement < RuntimeError; end

  def self.create_mock t, options = {}
    acq_options = {
      logid: 'xml-sim',
      name: 'XML Simulator',
      gateway: 'GwXmlSim',
      dcc_provider: 'GwXmlSim',
      issuer_logid_csv: 'xml-sim',
      business_date: '00000000',
      pin_key_label: 'encdb_test',
    }.merge(options.delete(:acq) || {})
    acq = Acquirer.create_mock(acq_options[:logid], acq_options)

    tacq = t.add_terminal_acquiring_account({
      logid: acq.logid || 'xml-sim',
      terminal_id: t.id,
      acquirer_id: acq.id,
      tid: '4874844',
      mid: '47847487438734',
      name: 'Roko Shop',
      city: 'Michigang',
      country: 'US',
      status: 'active'
    }.merge(options))

    tacq
  end

  def gateway_factory ctx = nil, options = {}
    ctx = ClientApi::V10::Context.new unless ctx

    ctx.merchant ||= merchant
    ctx.terminal ||= terminal
    ctx.tacq     ||= self
    ctx.acquirer ||= acquirer

    Gateway::Registry.gateways.resolve(acquirer_gateway).new(ctx)
  end

  def dcc_provider_factory ctx
    Gateway::Registry.dcc_providers.resolve(acquirer_dcc_provider, allow_nil: true)&.new(ctx)
  end

  def settle! options = {}
    call_and_reload{ TerminalAcquiringAccount::SettleTerminalAcquiringAccount[self, options] }
  end

  def save_changes_and_log options = {}
    except = [:created_at, :updated_at]
    AuditLog.save_changes_and_log(self, {except: except}.merge(options))
  end

end
