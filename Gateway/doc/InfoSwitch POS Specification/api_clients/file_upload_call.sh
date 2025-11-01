#!/bin/sh

if [ -z "$HOST" ]; then
  host='https://infoswitch.herokuapp.com'
else
  host=$HOST
fi


echo
echo -n "RESPONSE: "
echo
curl -s -H 'is-options: ENCRYPTION:true FILE_NAME=mylog.txt' -H 'Authorization: InfoSwitch-HMAC-SHA512-fixed 1594d3570566b7f269d9710a2aa29ca55403d14a4c5a3989b1450749c676cd60 1edf198c2799ce11d325a0290cdfea482df07b96fd0f10ea4443ea049cfcd6290e5bfdb0a06a2cc1d90ac2ce8eb55ec160c8a7dfc19b6252098684ffef3038c9 RIkNigz/wPSTvXXOYoRR1Q==' -X POST "$host/file-api/v1.0/upload" -d '@../../test/fixtures/sample_log_file.log'
