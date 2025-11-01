module InfoWalletApi
  class GetBalances
    include Functional

    def call raw_request
      request = JSON.parse(raw_request).with_indifferent_access
      infowallet = InfoWallet.new request[:api_token], request[:api_secret]

      rv = infowallet.fetch_balances request[:wallet_logid], request[:account_uri]
      { response: rv }
    end
  end
end

