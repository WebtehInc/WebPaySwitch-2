require_relative 'boot'

require 'rails/all'

require 'dotenv-rails'
Dotenv::Railtie.load

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

module InfoSwitchAdmin
  class Application < Rails::Application
    # Initialize configuration defaults for originally generated Rails version.
    config.load_defaults 5.0

    # Settings in config/environments/* take precedence over those specified here.
    # Application configuration can go into files in config/initializers
    # -- all .rb files in that directory are automatically loaded after loading
    # the framework and any gems in your application.

    config.eager_load_paths += %W(#{Rails.root}/lib)

    config.eager_load_paths += Dir["#{Rails.root}/modules/*/lib"]

    config.active_record.belongs_to_required_by_default = false
  end
end
