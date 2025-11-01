class TerminalSettlementDecorator < ApplicationDecorator
  delegate_all

  def authorize_amount; to_money(model.authorize_amount); end
  def purchase_amount;  to_money(model.purchase_amount);  end
  def capture_amount;   to_money(model.capture_amount);   end
  def void_amount;      to_money(model.void_amount);      end
  def refund_amount;    to_money(model.refund_amount);    end


  private

  def to_money int
    "%.2f" % (int / 100.0).to_s
  end

end
