module Gateway

  class GatewayError < RuntimeError; end

  class BaseGateway < Struct.new(:ctx)

    include Gateway::Helpers::IsoUtil

    attr_accessor :ot, :oreq, :oresp, :sd

    delegate :acq_request, :acq_response,
      :trx,
      :merchant, :terminal, :tacq, :acquirer,
      :crypto,
      :validation_error!,
      :log_and_go,
      to: :ctx

    delegate :tid, :mid, :mcc, :name, :city, :postal_code, :country, :batch_id,
      to: :tacq, prefix: true

    delegate :logid,
      to: :acquirer, prefix: true

    delegate :store_acq_request_attributes,
      to: :transaction_store


    def acq_response_codes_map rc
      throw "implement me in child classes"
    end

    def prepare
      acq_request.transaction_type ||= build_acq_transaction_type

      if ['dcc', 'authorize', 'purchase', 'refund'].include?(transaction_type)
        acq_request.reference_number = trx.id
      end
      store_acq_request_attributes trx, acq_request

      if ['void', 'capture', 'adjustment', 'refund', 'technical_reversal', 'auto_reversal'].include?(transaction_type)
        @ot = ctx.acq_request.original_transaction

        unless @dont_need_original_transaction_elements
          @oreq, @oresp = Helpers::FetchOriginalTransactionElements[ctx.acq_request.original_transaction]

          if ['technical_reversal', 'auto_reversal'].include?(transaction_type)
            validation_error!(ResponseCode::RC_TRANSACTION_NOT_FOUND, append: 'cant find original data elements') unless @oreq

          end
        end
      end
    end


    private

    def initiate_saf_autoreversal t
      return nil unless t.terminal

      request = {
        authenticity_token: t.terminal.authenticity_token,
        application_version: 'executed by gateway',
        reversal_reason: 'exception',
        systan: t.systan,
      }

      ClientApi::V10::TechnicalReversal::Delayed.perform_async(request)
    end

    def new_business_date?
      if ctx.acq_request.original_transaction
        if ctx.acq_request.original_transaction.business_date != ctx.acquirer.business_date
          return true
        end
      end

      false
    end

    def new_batch?
      if ctx.acq_request.original_transaction.tacq_batch_id
        if ctx.acq_request.original_transaction.tacq_batch_id != ctx.tacq.batch_id
          return true
        end
      end

      false
    end

    def transaction_type
      ctx.transaction_type
    end

    def acq_transaction_type
      acq_request.transaction_type
    end

    def build_acq_transaction_type
      if %w(authorize purchase capture adjustment direct_payment).include?(transaction_type)
        transaction_type # purchase, capture
      elsif transaction_type == 'void'
        'authorize_rev'
      else
        ot = ctx.acq_request.original_transaction || raise("no original transaction found")
        rev_acq_trx_type = ot.acq_transaction_type.to_s
        rev_acq_trx_type += '_rev' unless ot.acq_transaction_type.to_s =~ /_rev/

        if transaction_type =~ /_reversal/
          transaction_type
        elsif transaction_type == 'refund'
          if new_batch?
            'refund'
          else
            if ot.acq_transaction_type == 'authorize'
              'capture_rev'
            else
              rev_acq_trx_type
            end
          end
        else
          raise "unhandled transaction_type: #{transaction_type}"
        end
      end
    end

    def transaction_store
      ClientApi::V10::TransactionStore.new(ctx)
    end
  end
end
