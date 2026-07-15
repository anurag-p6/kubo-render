#!/bin/sh

ipfs init --profile=server 2>/dev/null || true

ipfs config Addresses.API "/ip4/0.0.0.0/tcp/${PORT:-5001}"
ipfs config Addresses.Gateway "/ip4/0.0.0.0/tcp/8080"
ipfs config --json API.HTTPHeaders.Access-Control-Allow-Origin '["*"]'
ipfs config --json API.HTTPHeaders.Access-Control-Allow-Methods '["PUT","POST","GET"]'
ipfs config --json API.HTTPHeaders.Access-Control-Allow-Headers '["Authorization","Content-Type"]'

exec ipfs daemon --migrate
