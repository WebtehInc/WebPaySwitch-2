class ExchangeRate < Sequel::Model

  class UnsupportedCurrencyConversion < RuntimeError; end

  class Worker
    include Sidekiq::Worker
    sidekiq_options lock: :until_and_while_executing
    def perform action, target, *args
      if action.to_s == 'import'
        if target.to_s == 'hnb'
          return ExchangeRate.import_hnb!
        end
      end
      raise "unhandled case #{action} #{target} #{args}"
    end
  end

  # takes amount in currency on the provider and changes it to target_currency
  def self.calculate provider, amount, currency, target_currency
    rate_record = get_rate(provider, currency, target_currency)
    raise UnsupportedCurrencyConversion.new("#{provider} does not support #{currency} => #{target_currency}") unless rate_record
    {
      amount: ( amount * rate_record.rate ).round,
      rate: rate_record.rate
    }
  end

  def self.get_rate provider, base_currency, target_currency
    ExchangeRate.where(provider: provider.to_s, base_currency: base_currency, target_currency: target_currency).
      order(:id).
      last
  end

  def self.set_rate provider, base_currency, target_currency, rate
    r = get_rate(provider, base_currency, target_currency) ||
      new(provider: provider, base_currency: base_currency, target_currency: target_currency)
    old_rate = r.rate
    r.rate = rate
    InfoSwitch.log.info(provider: provider, base_currency: base_currency, target_currency: target_currency, new_rate: rate, old_rate: old_rate)
    r.save_changes
  end

  def self.import_hnb!
    InfoSwitch.log.info("HNB import")
    exchange_rates_hash = JSON.parse(Faraday.get("https://easy-exchange-rates.herokuapp.com/hnb/json").body)
    exchange_rates_hash['rates'].each do |rate|
      set_rate 'hnb', 191, rate['num'], 1 / ( rate['mean-rate'] / rate['unit'] )
    end
    InfoSwitch.log.info("Done")
  end

end
