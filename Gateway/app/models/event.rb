class Event < Sequel::Model

  SIMILARITY_COLUMNS = [ :worker, :error_class, :severity, :merchant_id, :terminal_id, :backtrace_hash ]

  RERAISE_ASSERTIONS = lambda{|e| raise e if ::InfoSig.env?(:test) && e.is_a?(Minitest::Assertion)}
  RERAISE_NOT_ASSERTIONS = lambda{|e| raise e unless ::InfoSig.env?(:test) && e.is_a?(Minitest::Assertion)}

  class Warning < RuntimeError; end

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

  def validate
    super
    self.severity ||= 'error' # argh!
    errors.add(:frequency, 'is too high') if similar.where{created_at > 2.seconds.ago}.count > 1 and !Thread.current[:skip_validation_throttling_in_tests]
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
    RERAISE_ASSERTIONS[e]

    options = options.dup

    trx = options.delete(:trx)
    transaction_id = options.delete(:transaction_id) || trx&.id
    trx ||= Transaction[transaction_id] if transaction_id
    terminal_id = options.delete(:terminal_id) || trx&.terminal_id
    terminal = trx&.terminal || Terminal[terminal_id] if terminal_id
    merchant_id = options.delete(:merchant_id) || terminal&.merchant_id

    reference = options.delete(:reference)
    reference_id = reference.id&.to_i if reference.respond_to?(:id)
    reference_class_name = reference.class.to_s if reference

    request = options.delete(:request)
    params = options.delete(:params)
    severity = options.delete(:severity)
    skip_database = options.delete(:skip_database)
    skip_trace    = options.delete(:skip_trace)

    unless severity
      if e.is_a?(Warning) or e.is_a?(ValidationRaisable::ValidationError)
        severity = 'warn'
      else
        severity = 'error'
      end
    end

    # Event.create! if ::InfoSwitch.env.production? unless skip_database # for logging problems debugging
    trace_exception e, severity: severity unless skip_trace || severity == 'warn'

    event = Event.new(
      merchant_id:     merchant_id,
      terminal_id:     terminal_id,
      transaction_id:  transaction_id,
      reference_class: reference_class_name,
      reference_id:    reference_id,
      severity:        severity,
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
    event.request = dump_to_json{ request } if request

    event.save unless skip_database

    event
  rescue Exception => e
    if !skip_database && !e.is_a?(Sequel::ValidationFailed)
      Event.new.save
    end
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
    # RERAISE_ASSERTIONS[e]
  end

  def self.log_and_raise options = {}
    yield
  rescue Exception => e
    Event.exception e, options
    raise e
  end

  dataset_module do

    def classes_of_similar_events
      select_group(*SIMILARITY_COLUMNS)
    end

    def compact_events!
      rv = classes_of_similar_events.map do |event|
        count, counter_sum = nil, nil

        last_event = Event.where(event.values).order(:id).last
        DB.transaction do
          count, counter_sum = last_event.destroy_similar_except_last
          last_event.update(counter: counter_sum + last_event.counter.to_i)
        end

        [ event.values, last_event.counter ]
      end.
        compact


      Hash[rv]
    end

  end



  def ddos_scope
    similar.where{ created_at > 5.seconds.ago }
  end

  def similar_except_me
    similar.exclude(id: self.id)
  end

  def similar
    where_hash = Hash[
      SIMILARITY_COLUMNS.map{|c| [c, send(c)]}
    ]
    Event.where(where_hash)
  end

  def destroy_similar_except_last
    count = similar_except_me.sum(:counter).to_i

    [ similar_except_me.delete, count ]
  end

  def self.purge_old(options = {})
    options[:warn_period]  ||= 4 # in days, for low priority
    options[:other_period] ||= 12 # in days, for other priorities

    result = {}

    result[:warn] =  Event.where{created_at < options[:warn_period].to_i.days.ago}.where(:severity => 'warn').delete
    result[:other] = Event.where{created_at < options[:other_period].to_i.days.ago}.delete

    result
  end



  private

  def shiny_string key, value
    "\e[32m#{key}:\e[0m #{value}"
  end

  def trace_exception
    if InfoSwitch.env == :test
      rv = pretty_trace
      unless $__event_no_errors_trace
        puts rv
      end
    else
      self.severity = severity || 'error' rescue 'error'
      InfoSwitch.log.send(severity, e)
    end
  end

  def self.trace_exception e, options = {}
    severity = options.delete(:severity) || 'error' rescue 'error'

    return InfoSwitch.log.send(severity, e) unless e.is_a?(Exception) && options.is_a?(Hash)
    return if $__event_no_errors_trace

    skip_framework = options.delete(:skip_framework)
    highlight = options.delete(:highlight)
    backtrace = e.backtrace

    if skip_framework
      backtrace.filter! do |line|
        line =~ /#{InfoSwitch.root}/
      end
    end

    if highlight
      backtrace.map! do |line|
        if line =~ /_test.rb.*:in .*test_/
          line.color.magenta
        elsif line =~ /#{InfoSwitch.root}/
          line
        else
          line.color.gray
        end
      end
    end

    output = "#{e.class} #{e.message}\n#{backtrace.join("\n")}"
    InfoSwitch.log.send(severity, output)
  end

end
