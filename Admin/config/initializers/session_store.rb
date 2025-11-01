# Be sure to restart your server when you modify this file.

Rails.application.config.session_store :cookie_store, {
  key: "_InfoSwitchAdmin_#{ENV['INSTALLATION']}_#{ENV['DEVELOPMENT_SYSTEM']}_session",
  expire_after: 60.minutes,
  # Because the server is typically running without SSL in the data center, enforcing
  # secure: true cookies erases them between apache/nginx and the puma server
  #
  # TODO
  #
  # secure: InfoSwitch.https_enforced?,
  httponly: true,
  cookie_only: true
}
