#!/bin/sh

if [ $# -ne 2 ]; then
  echo "Example:"
  echo "   ./referencing_api_call.sh capture :rrn"
  echo "   ./referencing_api_call.sh refund :rrn"
  echo "   ./referencing_api_call.sh void :rrn"
  echo "   ./referencing_api_call.sh technical-reversal :rrn"
  echo
  echo "where :rrn is the RRN of an authorization or purchase"
  echo
  exit 1
fi

action=$1
rrn=$2

if [ -z "$HOST" ]; then
  host='https://infoswitch.herokuapp.com'
else
  host=$HOST
fi


request_json=$(curl -s "$host/api/v1.0-mock/$action/$rrn" 2>/dev/null)
authorization_header=$(curl -s -X POST "$host/api/v1.0-mock/authorization-header" -H "EXP-PATH: /api/v1.0/$action" -d "$request_json")


echo
echo "REQUEST: $request_json"
echo "auth header: $authorization_header"
echo
echo -n "RESPONSE: "
curl -X POST $host/api/v1.0/$action -H "Authorization: $authorization_header" -d "$request_json"
echo
