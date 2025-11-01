class CurrencyCode

  # Extracted from: https://developer.mastercard.com/page/iso-4217-currency-codes
  #   1. copy-pasted into kwrite => regexp replace \t to ,
  #   2. then copy paste this csv to ruby under a variable
  #   3. apply this conversion process
  #   4. and then do JSON.pretty_generate(rv) to get the output that you'll put into the JSON
  def self.hash_from_csv_from_MC csv
    ary = csv.split("\n").map{|x| x.split(",")}.
      select{|x| not x[0] =~ /XXX/ }.
      map{|x| [x[2].to_i, {alpha3: x[1], exponent: x[3].to_i, name: x[0]}]}.
      sort

    Hash[ary]
  end

  def self.currency_data
    rv = JSON.parse(File.read(InfoSig.root + "/config/currencies.json"))
    Dir[InfoSwitch.root + "/modules/*/config/currencies.json"].each do |json|
      rv += JSON.parse(File.read(json))
    end

    rv
  end

  def self.find iso_numeric
    all[iso_numeric]
  end

  def self.exponent iso_numeric
    find(iso_numeric)[:exponent]
  end

  def self.all
    Thread.current[:currency_codes] ||= begin
      rv = currency_data

      HashWithIndifferentAccess[rv.map{|k, v| [k.to_i, v]}]
    end
  end

end
