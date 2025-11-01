module InfoWalletApi
  class CreateOrUpdateAccount
    include Functional

    def call raw_request
      request = JSON.parse(raw_request).with_indifferent_access
      infowallet = InfoWallet.new request[:api_token], request[:api_secret]

      rv = infowallet.create_or_update_account request[:wallet_logid], request[:account_logid]
      { response: rv }
    end
  end
end
