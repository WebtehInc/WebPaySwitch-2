module InfoWalletApi
  class UpdateBalances
    include Functional

    def call raw_request
      request = JSON.parse(raw_request).with_indifferent_access
      infowallet = InfoWallet.new request[:api_token], request[:api_secret]

      rv = infowallet.make_transfer request[:wallet_logid], transfer_attributes(request)
      { response: rv }
    end

    private

    def transfer_attributes request
      {
        from_uri: request[:from_uri],
        to_uri: request[:to_uri],
        trx_amount: request[:trx_amount],
        fee_amount: request[:fee_amount],
        currency: request[:currency]
      }
    end
  end
end
