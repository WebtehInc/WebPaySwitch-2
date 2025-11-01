module ApiHelper
  class Context < ActiveSupport::HashWithIndifferentAccess

    def initialize *args, &block
      super(*args, &block)
      self[:env] = ActiveSupport::HashWithIndifferentAccess.new
    end

    def env
      self[:env]
    end

    def terminal
      self[:terminal]
    end

    def merchant
      self[:merchant] ||= terminal.try(:merchant)
    end

    def request
      self[:request]
    end

    def request= request
      self[:request] = request
      if self[:request].is_a?(Hash)
        self[:request] = self[:request].with_indifferent_access
      end
      self[:request]
    end

    def response
      self[:response]
    end

    def response= response
      self[:response] = response.with_indifferent_access
    end

    def terminal= terminal
      return nil unless terminal
      self[:terminal] = terminal
      self[:terminal_id] = terminal.id
      self[:merchant_id] = terminal.merchant_id

      terminal
    end

    def merchant= merchant
      return nil unless merchant
      self[:merchant_id] = merchant.id
      self[:merchant] ||= merchant

      merchant
    end

  end
end
