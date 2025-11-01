#!/bin/sh

if [ $# -ne 1 ]; then
  echo "Example:"
  echo "   ./api_call.sh prepare-transaction"
  echo "   ./api_call.sh authorize-or-purchase"
  echo "   ./api_call.sh technical-reversal       => will reverse last transaction"
  echo "   ./api_call.sh configure-terminal"
  echo "   ./api_call.sh close-day"
  echo
  exit 1
fi

action=$1

if [ -z "$HOST" ]; then
  host='https://infoswitch.herokuapp.com'
else
  host=$HOST
fi

if [ -z "$MOCK_HOST" ]; then
  mock_host=$host
else
  mock_host=$MOCK_HOST
fi

request_json=$(curl -s "$mock_host/api/v1.0-mock/$action" 2>/dev/null)
authorization_header=$(curl -s -X POST "$mock_host/api/v1.0-mock/authorization-header" -H "EXP-PATH: /api/v1.0/$action" -d "$request_json")

echo
echo "REQUEST: $request_json"
echo "auth header: $authorization_header"
echo
echo -n "RESPONSE: "
curl -X POST $host/api/v1.0/$action -H "Authorization: $authorization_header" -d "$request_json"
echo
