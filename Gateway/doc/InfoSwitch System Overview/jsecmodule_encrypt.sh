#!/bin/bash

read -r -d '' request_json << EOM
{
  "action": "encrypt",
  "clear":  "abcdefgh",
  "key": "tmk_test"
}
EOM

host="https://jsecmodule.herokuapp.com/crypto"
curl -s -X POST "$host" -d "$request_json"

