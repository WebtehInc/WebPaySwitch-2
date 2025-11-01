class TerminalAcquirerSettlementDecorator < ApplicationDecorator
  delegate_all

  def authorize_amount; to_money(model.authorize_amount); end
  def purchase_amount;  to_money(model.purchase_amount);  end
  def capture_amount;   to_money(model.capture_amount);   end
  def refund_amount;    to_money(model.refund_amount);    end

  def authorize_rev_amount; to_money(model.authorize_rev_amount); end
  def purchase_rev_amount;  to_money(model.purchase_rev_amount);  end
  def capture_rev_amount;   to_money(model.capture_rev_amount);   end
  def refund_rev_amount;    to_money(model.refund_rev_amount);    end


  private

  def to_money int
    "%.2f" % (int / 100.0).to_s
  end

end
