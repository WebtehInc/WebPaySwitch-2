class TerminalKey < ActiveRecord::Base
  belongs_to :terminal
  belongs_to :merchant

  has_paper_trail meta: {
    :merchant_id => lambda{ |record| record.merchant_id }
  }

end
