class SecureVault
  class SecureVaultException < StandardError; end
  class InvalidResponse < SecureVaultException; end
  class ForbiddenActionException < SecureVaultException; end

  attr_accessor :authenticity_token
  attr_accessor :shared_secret

  def initialize(authenticity_token, shared_secret, configuration = {}) # (authenticity_token = "52c303b0-153d-43ab-b8cc-e2b36525f942", shared_secret = "yocHzFeZCaa29fk-1mqYow")
    @authenticity_token = authenticity_token
    @shared_secret = shared_secret
    @configuration = {
      url: configuration[:url],
      ssl: configuration[:ssl]
    }
  end

  def store_pan clear, expiration_date, options = {}
    # 1 month is for safety margin if card has expired but there are still some late charges
    keep_until = parse_pos_date(expiration_date) + 1.month
    request = {
      path: 'secure_entity_api/store',
      authenticity_token: @authenticity_token,
      digest: digest(@authenticity_token, clear, @shared_secret),
      type: "credit_card_pan",
      clear: clear,
      keep_until: keep_until,
    }.merge(options)
    __api_call request
  end

  def fetch token
    request = {
      path: 'secure_entity_api/fetch',
      authenticity_token: @authenticity_token,
      digest: digest(authenticity_token, token, @shared_secret),
      token: token
    }
    __api_call request
  end

  def update token, options = {}
    raise ForbiddenActionException, "Update action is disabled"
    request = {
      path: 'secure_entity_api/update',
      authenticity_token: authenticity_token,
      digest: digest(@authenticity_token, token, @shared_secret),
      keep_until: 3.months.from_now,
      token: token
    }.merge(options)

    __api_call request
  end

  def delete token, options = {}
    update token, {keep_until: Time.now}
  end

  private

  def __api_call request
    path = request.delete(:path)
    json_response = Transporter::FaradayHttp[
      "#{@configuration[:url]}#{path}.json",
      headers: { 'Content-Type' => 'application/json', 'Accept' => 'application/json' },
      ssl: @configuration[:ssl],
      body: request.to_json
    ]

    begin
      response = JSON.parse json_response[:body]
    rescue JSON::ParserError => e
      raise InvalidResponse, "SecureVault returned a funny response #{json_response[:body]}"
    end

    raise InvalidResponse, "SecureVault returned status #{response['status']}" unless response['status'] == 'accepted'
    raise InvalidResponse, "Response seems malformed: #{response}" unless response['secret'].present?

    response['secret']
  end

  def digest *values
    Digest::SHA1.hexdigest(values.map(&:to_s).join('-'))
  end

  # pos_date is in 'YYmm' format and looks like this: e.g. November, 2019 == 1911
  def parse_pos_date date
    month = date.to_s.slice(2..3)
    year = Time.now.year.to_s.slice(0..1) + date.to_s.slice(0..1)

    Time.parse("#{month}/#{year}")
  end
end
