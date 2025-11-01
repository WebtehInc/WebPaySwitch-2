class CreditCard

  attr_accessor :pan

  NULL_PAN = '0000000000000000000'

  def self.card_data
    rv = JSON.parse(File.read(InfoSig.root + "/config/credit_card_types.json"))
    Dir[InfoSwitch.root + "/modules/*/config/credit_card_types.json"].each do |json|
      rv += JSON.parse(File.read(json))
    end

    rv
  end

  def self.card_types
    Thread.current[:card_types] ||= begin
      rv = card_data.map{ |spec|
        r = spec.with_indifferent_access.merge(
          weight: calculate_weight(spec['range'])
        )

        r
      }.sort_by { |spec| spec[:weight] }.reverse

      rv
    end
  end

  def self.card_types_with_installments_for_issuer *issuers
    card_types.
      select{|h| h[:installments] }.
      select{|h| issuers.include?(h[:issuer])}
  end

  def self.mock_pan_from_masked_pan masked_pan
    split_pan = masked_pan.split(/([^0-9]+)/)
    bin = split_pan.shift
    middle5 = TestableSecureRandom.rand(10**4..10**5)
    last4 = split_pan.pop

    luhn = 10.times.detect{|luhn| CreditCard.new("#{bin}#{middle5}#{luhn}#{last4}").valid?}
    "#{bin}#{middle5}#{luhn}#{last4}"
  end

  def initialize pan
    @pan = pan.try(:to_s) || NULL_PAN
  end

  def null?
    pan == NULL_PAN
  end

  def valid?
    return false if null?
    valid_card_number_length? && valid_card_checksum?
  end

  def masked
    pan.length > 10 ? pan[0...6] + "-xxx-xxx-" + pan[-4..-1] : nil
  end

  def [](arg)
    to_h[arg]
  end

  def brand
    resolve_card_type[:brand]
  end

  def issuer
    resolve_card_type[:issuer]
  end

  def installments?
    resolve_card_type[:installments]
  end

  def in_bin_range range
    min = force_to_len range.first, pan.length, "0"
    max = force_to_len range.last,  pan.length, "9"

    min <= pan && pan <= max
  end

  def to_h
    resolve_card_type || {}
  end

  def resolve_card_type
    return false if @resolve_card_type == false

    @resolve_card_type ||=
      self.class.card_types.detect do |spec|
        in_bin_range(spec[:range])
      end or false
  end


  private

  def self.force_to_len str, len, chr
    return nil unless str
    str.to_s.ljust(len, chr)[0...len]
  end
  delegate :force_to_len, to: 'self.class'

  def valid_card_number_length? #:nodoc:
    pan.length >= 12
  end

  # Checks the validity of a card number by use of the the Luhn Algorithm.
  # Please see http://en.wikipedia.org/wiki/Luhn_algorithm for details.
  def valid_card_checksum? #:nodoc:
    sum = 0
    for i in 0..pan.length
      weight = pan[-1 * (i + 2), 1].to_i * (2 - (i % 2))
      sum += weight < 10 ? weight : weight - 9
    end

    (pan[-1, 1].to_i == (10 - sum % 10) % 10)
  end

  # greater weight = smaller bin range
  def self.calculate_weight range
    scope_size = range.map{ |bin| bin.to_s.length }.max
    padded_range = [ force_to_len(range.first, scope_size, "0"), force_to_len(range.last, scope_size, "9") ]

    first_diff_idx = -1
    diff = nil
    scope_size.times do |idx|
      diff = padded_range[1][idx].to_i - padded_range[0][idx].to_i and break if padded_range[0][idx] != padded_range[1][idx]
      first_diff_idx += 1
    end
    first_diff_idx += 1

    weight = first_diff_idx * 100
    weight += 10 - diff.to_i if diff

    weight
  end
end
