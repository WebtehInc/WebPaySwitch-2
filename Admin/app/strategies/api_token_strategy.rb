class ApiTokenStrategy < Warden::Strategies::Base
  def valid?
    api_token.present?
  end

  def authenticate!
    admin_user = AdminUser.find_by(api_token: decode_api_token(api_token))

    if admin_user
      success!(admin_user)
    else
      fail!('Invalid email or password')
    end
  end

  private

  def api_token
    env['HTTP_AUTHORIZATION'].to_s.remove('Bearer ')
  end

  def decode_api_token jwt_token
    decoded = JWT.decode(jwt_token, Rails.application.secrets.secret_key_base, true)
    decoded[0]['api_token']
  end
end
