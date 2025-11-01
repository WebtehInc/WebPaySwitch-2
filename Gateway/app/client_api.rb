module ClientApi

end

# v1.0
module ClientApi::V10; end
require_relative "client_api/v1.0/base"
require_relative "client_api/v1.0/helpers/transaction_helpers"
InfoSwitch.require_files "./app/client_api/v1.0/helpers/*.rb"
InfoSwitch.require_files "./app/client_api/v1.0/prepare_transaction/*.rb"
InfoSwitch.require_files "./app/client_api/v1.0/*.rb"
