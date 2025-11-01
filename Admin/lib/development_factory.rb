class DevelopmentFactory

  def self.terminal *args
    new.terminal(*args)
  end

  def terminal attrs
    t_attrs = {
      merchant_id: attrs[:merchant_id],

      name: attrs[:name],
      authenticity_token: attrs[:authenticity_token],
      secret: attrs[:secret],

      tmk: 'tmk_test:rjmyFgG6cMMWiSXe+tC2Wq45shYBunDD', # clear is 8ad310f2f1c8256b98f1405ee97ae5e58ad310f2f1c8256b
      tmk_kcv: '388603',

      load_balancer: attrs[:load_balancer] || 'DummyBalancer',
      default_acquirer_logid: attrs[:default_acquirer_logid] || 'xml-sim',
      debug: attrs[:debug],

      terminal_parameters: {'answer' => 42},

      status: 'active'
    }
    terminal = Terminal.find_by_authenticity_token(attrs[:authenticity_token]) || Terminal.new
    terminal.update(t_attrs)

    printf "  OK - #{attrs[:name]} ("

    if attrs[:tacq].is_a? Array
      attrs[:tacq].each do |tacq|
        create_tacq(terminal, tacq)
      end
    else # is a Hash
      create_tacq(terminal, attrs[:tacq])
    end

    puts ")"
  end


  private

  def create_tacq terminal, attributes = {}
    attributes = {} if attributes == :default

    tacq_attrs = {
      acquirer_id: Acquirer.find_by_logid('xml-sim').id,
      merchant_id: terminal.merchant_id,
      tid: '4874844',
      mid: '47847487438734',
      name: 'Test Merchant',
      city: 'Zagreb',
      postal_code: '10000',
      country: 'HR',
      mcc: '5411',

      status: 'active'
    }.merge(attributes || {})

    tacq = TerminalAcquiringAccount
             .create!(tacq_attrs.merge(terminal_id: terminal.id))
    printf tacq.acquirer.logid + " "
  end

end
