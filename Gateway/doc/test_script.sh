#!/bin/bash

# hmf: TODO
function get_rrn {
  echo $1|sed -r 's/.*.reference_number.:([^,]*).*/\1/'
}

API_CALL="./api_clients/api_call.sh"
REF_API_CALL="./api_clients/referencing_api_call.sh"

$API_CALL configure-terminal

$API_CALL prepare-transaction && $API_CALL authorize-or-purchase
$API_CALL prepare-transaction && $API_CALL authorize-or-purchase
$API_CALL prepare-transaction && $API_CALL authorize-or-purchase
$API_CALL prepare-transaction && $API_CALL authorize-or-purchase && $API_CALL technical-reversal
$API_CALL prepare-transaction && $API_CALL authorize-or-purchase
$API_CALL prepare-transaction && $API_CALL authorize-or-purchase
$API_CALL prepare-transaction && $API_CALL authorize-or-purchase && $API_CALL void
$API_CALL prepare-transaction && $API_CALL authorize-or-purchase
$API_CALL prepare-transaction && $API_CALL authorize-or-purchase
$API_CALL prepare-transaction && $API_CALL authorize-or-purchase && $API_CALL capture && $API_CALL refund
$API_CALL prepare-transaction && $API_CALL authorize-or-purchase
$API_CALL prepare-transaction && $API_CALL authorize-or-purchase
$API_CALL prepare-transaction && $API_CALL authorize-or-purchase && $API_CALL refund
$API_CALL prepare-transaction && $API_CALL authorize-or-purchase
$API_CALL prepare-transaction && $API_CALL authorize-or-purchase
$API_CALL prepare-transaction && $API_CALL authorize-or-purchase
$API_CALL prepare-transaction && $API_CALL authorize-or-purchase

$API_CALL close-day
echo
