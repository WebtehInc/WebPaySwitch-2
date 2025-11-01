module ApiAuthorization

  def self.approved!
    ApiAuthorization::Result.new
  end

end

InfoSwitch.require_files "./app/base/api_authorization/**/*.rb"
