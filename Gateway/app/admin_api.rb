module AdminApi
  AUTHENTICITY_TOKEN = InfoSwitch.get_env('ADMIN_API_AUTHENTICITY_TOKEN', 'e7e1baf460294657470a8ba57a2804beec9e7c103bc09aa05ab4be691c01c0c21bfc0fbe54a1e37ab782be4c11e6fae7b2376e280c5b8dd38e6fa0d3d74932e3')
  SECRET = InfoSwitch.get_env('ADMIN_API_SECRET', '6bbdec1a8e5db2523799f3b914a6efe7d90f9f4594564edcc0b45499e7195807963b772e34cd83871cafd4e3f73ed656af92b5462459f0542fe49bb5271b2ca7')
  module V10

  end
end

# require the implementations
InfoSwitch.require_files "./app/admin_api/v1.0/*.rb"
