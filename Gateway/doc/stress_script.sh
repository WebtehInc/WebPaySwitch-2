#!/bin/bash

# hmf: TODO
function get_rrn {
  echo $1|sed -r 's/.*.reference_number.:([^,]*).*/\1/'
}

API_CALL="./api_clients/api_call.sh"
REF_API_CALL="./api_clients/referencing_api_call.sh"

for i in `seq 1 1000`; do
  date &>> ./stress_test_times.log
  time(
    $API_CALL configure-terminal &>/dev/null
    for i in `seq 1 6`; do
      (
        $API_CALL prepare-transaction && $API_CALL authorize-or-purchase
        $API_CALL prepare-transaction && $API_CALL authorize-or-purchase
        $API_CALL prepare-transaction && $API_CALL authorize-or-purchase
        $API_CALL prepare-transaction && $API_CALL authorize-or-purchase && $API_CALL technical-reversal
        $API_CALL prepare-transaction && $API_CALL authorize-or-purchase
        $API_CALL prepare-transaction && $API_CALL authorize-or-purchase && $API_CALL void
        $API_CALL prepare-transaction && $API_CALL authorize-or-purchase
        $API_CALL prepare-transaction && $API_CALL authorize-or-purchase && $API_CALL capture && $API_CALL refund
        $API_CALL prepare-transaction && $API_CALL authorize-or-purchase
        $API_CALL prepare-transaction && $API_CALL authorize-or-purchase && $API_CALL refund
        $API_CALL prepare-transaction && $API_CALL authorize-or-purchase
      ) &>/dev/null &
    done
    wait;

    $API_CALL close-day &>/dev/null
  ) &>> ./stress_test_times.log
done
echo
