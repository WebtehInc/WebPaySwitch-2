class Event < ActiveRecord::Base

  belongs_to :merchant
  belongs_to :terminal
  belongs_to :a_transaction, class_name: 'Transaction', foreign_key: :transaction_id
  # has_one :owner, foreign_key: "category_id", class_name: "Transaction"

  class Data < HashWithIndifferentAccess
    STANDARD_KEYS = [
      :params,
      :request_url, :request_path, :request_format, :request_remote_ip,
      :session
    ]

    def params
      self[:params] ? JSON.parse(self[:params]) : nil
    end
  end

  class Backtrace < Array
  end

  class Request < HashWithIndifferentAccess
  end

  def data
    Data.new(JSON.parse(super))
  rescue JSON::ParserError, TypeError
    Data.new({"error" => "JSON parse error of '#{super}'"})
  end

  def backtrace
    Backtrace.new(JSON.parse(super))
  rescue JSON::ParserError, TypeError
    Backtrace.new(["JSON parse error of '#{super}'"])
  end

  def request
    Request.new(JSON.parse(super))
  rescue JSON::ParserError, TypeError
    Request.new({"error" => "JSON parse error of '#{super}'"})
  end

  # defines getters for attributes nested within the data field
  Data::STANDARD_KEYS.each do |key|
    define_method key do
      data[key]
    end
  end

  def self.exception_in_controller(e, params, request, options = {})
    $STOP = true
    exception(
      e,
      options.merge(
        params:  params,
        request: Request.new(request.env),
        request_url: request.url,
        request_path: request.path,
        request_format: request.format.to_s,
        request_remote_ip: request.remote_ip.to_s
      )
    )
  end

  def application_backtrace
    if InfoSwitch.heroku?
      backtrace.
        reject{|x| x=~/\/app\/vendor\//}.
        map{|x| x.gsub(/^\/app/, '')}
    else
      backtrace.
        reject{|x| x=~/\.rvm\/gems\//}.
        reject{|x| x=~/org\/jruby/}.
        map{|x| x.gsub(::InfoSwitch.root.parent.to_s, '')}
    end
  end

  def pretty_trace
    rv = "==========================================\n"
    rv << shiny_string("exception", "#{error_class}: #{error_message}") + "\n"
    rv << shiny_string("created_at", created_at) + "\n"
    rv << shiny_string("ID", id) + "\n"
    rv << shiny_string("backtrace", "\n" + (backtrace || []).reject{|x| not x.to_s =~ /#{File.basename(::InfoSwitch.root)}/ }.join("\n    ")) + "\n"
    rv
  end

  def self.dump_to_json error_result = nil
    yield.to_json
  rescue Exception => e
    exception e, skip_trace: true
    error_result
  end

  def self.exception e, options = {}
    options = options.dup
    merchant_id = options.delete(:merchant_id)
    terminal_id = options.delete(:terminal_id)
    transaction_id = options.delete(:transaction_id)
    reference = options.delete(:reference)
    reference_id = reference_id if reference.respond_to?(:id)
    reference_class_name = reference.class.to_s if reference
    request = options.delete(:request)
    params = options.delete(:params)
    skip_database = options.delete(:skip_database)
    skip_trace    = options.delete(:skip_trace) || !InfoSwitch.heroku? || InfoSwitch.env == 'test'

    # Event.create! if ::InfoSwitch.env.production? unless skip_database # for logging problems debugging
    trace_exception e, options unless skip_trace

    event = Event.new(
      merchant_id:     merchant_id,
      terminal_id:     terminal_id,
      transaction_id:  transaction_id,
      reference_class: reference_class_name,
      reference_id:    reference_id,
      error_class:     e.try(:class).to_s[0...255],
      error_message:   e.try(:message).to_s[0...255],
      backtrace_hash:  Digest::SHA1.hexdigest(e.try(:backtrace).to_s),
      worker:          calculate_worker.to_s[0...255]
    )
    event.backtrace = dump_to_json{ Backtrace.new(e.backtrace) }

    # Data
    a_data = Data.new(options.deep_fix_utf8)
    a_data[:params] = dump_to_json{ params.deep_fix_utf8 } if params
    event.data = dump_to_json{ a_data }

    # TODO: REQUEST OBJECT IS CURSED
    # event.request = dump_to_json{ request } if request

    event.save unless skip_database

    event
  rescue Exception => e
    Event.new.save rescue nil unless skip_database
    trace_exception e, options
  end

  def self.calculate_worker
    if RUBY_ENGINE == 'jruby'
      # application + thread ID
      "#{Socket.gethostname || 'unknown'}:#{Thread.current.object_id}"
    elsif RUBY_ENGINE == 'ruby'
      # application + process ID
      "#{Socket.gethostname || 'unknown'}:#{Process.pid}"
    else
      throw "wtf is #{RUBY_ENGINE} ?"
    end
  end
  delegate :calculate_worker, to: 'self.class'

  def self.log_and_go options = {}
    yield
  rescue Exception => e
    Event.exception e, options
  end

  def self.log_and_raise options = {}
    yield
  rescue Exception => e
    Event.exception e, options
    raise e
  end

  def self.ransackable_attributes(_auth_object = nil)
    self.new.attributes.keys
  end

  def self.ransackable_associations(_auth_object = nil)
    @ransackable_associations ||= reflect_on_all_associations.map { |a| a.name.to_s }
  end

  private

  def shiny_string key, value
    "\e[32m#{key}:\e[0m #{value}"
  end

  def self.trace_exception e, options = {}
    thread_id = Thread.current.object_id
    backtrace = e.try(:backtrace).is_a?(Array) ? e.backtrace : []
    puts "TID #{thread_id} EXCEPTION: #{e.try(:class)}: #{e.try(:message)}\n#{backtrace.map{|s| "TID #{thread_id}\t#{s}"}.join("\n")}"
  end
  delegate :trace_exception, to: "self.class"

end
