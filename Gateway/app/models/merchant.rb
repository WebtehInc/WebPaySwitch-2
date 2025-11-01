class Merchant < Sequel::Model

  one_to_many :terminals
  one_to_many :terminal_acquiring_accounts
  one_to_many :terminal_keys

  plugin :serialization, :json, :callbacks
  plugin :serialization, :json, :custom_attributes


  def self.find_by_authenticity_token authenticity_token
    Merchant.where(:authenticity_token => authenticity_token).last
  end

  def to_s
    name
  end

end
