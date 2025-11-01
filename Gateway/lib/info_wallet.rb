class InfoWallet
  attr_reader :configuration, :bearer_token_cache_key

  BEARER_TOKEN_WAIT_TIMEOUT = 10.seconds

  def initialize api_token, api_secret, options = {}
    @configuration = {
      url: InfoSwitch.get_env('INFOWALLET_URL', 'https://infowallet-test.webteh.hr'),
      api_token: api_token,
      api_secret: api_secret,
    }

    @bearer_token_cache_key = CacheKey["InfoWallet/bearer-token/#{@configuration[:api_token]}"]
    @redlock_key = CacheKey["InfoWallet/redlock-cache-key/#{@configuration[:api_token]}"]
  end

  def get_bearer_token
    request = {
      random: TestableSecureRandom.uuid,
      api_token: @configuration[:api_token],
      timestamp: Time.now.strftime("%Y-%m-%d %H:%M:%S")
    }

    digest = Digest::SHA512.hexdigest(@configuration[:api_secret] + " " + request[:random] + " " + request[:timestamp])
    request.merge!(digest: digest, path: 'authorization/api/v1.0/get-bearer-token')

    rv = __simple_api_call request
    bearer_token_response = JSON.parse(rv[:body])

    CACHE.write(@bearer_token_cache_key, bearer_token_response['bearer_token'], expire_in: (bearer_token_response['bearer_token_expires_in'].to_i * 0.9).seconds)

    rv
  end

  def create_or_update_account wallet_logid, account_logid
    request = {
      random: TestableSecureRandom.uuid,
      path: "restricted/api/v1.0/accounts/#{wallet_logid}/create-or-update",
      api_token: @configuration[:api_token],
      logid: account_logid
    }

    __api_call request
  end

  def fetch_balances wallet_logid, account_uri
    request = {
      random: TestableSecureRandom.uuid,
      path: "restricted/api/v1.0/accounts/#{wallet_logid}/balances",
      api_token: @configuration[:api_token],
      uri: account_uri
    }

    __api_call request
  end

  def make_transfer wallet_logid, transfer_attributes
    request = {
      random: TestableSecureRandom.uuid,
      path: "restricted/api/v1.0/transactions/#{wallet_logid}/transfer",
      api_token: @configuration[:api_token],
      request_id: TestableSecureRandom.uuid,
      from_uri: transfer_attributes[:from_uri],
      to_uri: transfer_attributes[:to_uri],
      trx_amount: transfer_attributes[:trx_amount],
      fee_amount: transfer_attributes[:fee_amount],
      currency: transfer_attributes[:currency]
    }

    __api_call request
  end

  def make_admin_transfer wallet_logid, transfer_attributes
    request = {
      random: TestableSecureRandom.uuid,
      path: "restricted/api/v1.0/transactions/#{wallet_logid}/admin-transfer",
      api_token: @configuration[:api_token],
      request_id: TestableSecureRandom.uuid,
      from_uri: transfer_attributes[:from_uri],
      to_uri: transfer_attributes[:to_uri],
      trx_amount: transfer_attributes[:trx_amount],
      fee_amount: transfer_attributes[:fee_amount],
      currency: transfer_attributes[:currency]
    }

    __api_call request
  end

  private

  def __api_call request
    cached_bearer_token = CACHE.fetch(@bearer_token_cache_key)

    if cached_bearer_token.nil?
      REDLOCK.lock(@redlock_key, 1000) do |lock|
        if lock
          get_bearer_token
        else
          # error handling
          # This happens when getting new bearer token is already in process but it's not fetched yet
          wait_for_bearer_token
        end
      end
    end

    cached_bearer_token ||= CACHE.fetch(@bearer_token_cache_key)
    request.merge!(bearer_token: cached_bearer_token)
    rv = __simple_api_call request

    rv
  end

  def __simple_api_call request
    path = request.delete(:path)
    Transporter::FaradayHttp[
      "#{@configuration[:url]}/#{path}",
      headers: { 'Content-Type' => 'application/json', 'Accept' => 'application/json' },
      body: request.to_json
    ]
  end

  def wait_for_bearer_token
    count = 0
    lock_info = REDLOCK.lock(@redlock_key, 1000)

    while lock_info && count < BEARER_TOKEN_WAIT_TIMEOUT
      unless CACHE.fetch(@bearer_token_cache_key).nil?
        break
      end

      # 0.1 seconds delay between checking if bearer_token exists in redis
      sleep(BEARER_TOKEN_WAIT_TIMEOUT / 100)

      # using count dividable by nine to avoid lock being expired at any point, while also not extending it
      # until it is not close to expiring
      REDLOCK.lock(@redlock_key, 1000, extend: lock_info) if count % 9 == 0
      count += 1
    end
  end
end
