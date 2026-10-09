#!/bin/sh

ipfs init --profile=server 2>/dev/null || true

ipfs config Addresses.API "/ip4/0.0.0.0/tcp/${PORT:-5001}"
ipfs config Addresses.Gateway "/ip4/0.0.0.0/tcp/8080"
ipfs config --json API.HTTPHeaders.Access-Control-Allow-Origin '["*"]'
ipfs config --json API.HTTPHeaders.Access-Control-Allow-Methods '["PUT","POST","GET"]'
ipfs config --json API.HTTPHeaders.Access-Control-Allow-Headers '["Authorization","Content-Type"]'

# Listen for other IPFS nodes. Inside Docker the daemon only sees a private
# bridge address, which the DHT will not advertise.
ipfs config --json Addresses.Swarm '[
  "/ip4/0.0.0.0/tcp/4001",
  "/ip6/::/tcp/4001",
  "/ip4/0.0.0.0/udp/4001/quic-v1",
  "/ip6/::/udp/4001/quic-v1",
  "/ip4/0.0.0.0/udp/4001/quic-v1/webtransport",
  "/ip6/::/udp/4001/quic-v1/webtransport"
]'

# Reachable from the public internet even when port 4001 is not mapped
# (Render). A VPS with 4001 published should also set ANNOUNCE_IP.
ipfs config --json Swarm.RelayClient.Enabled true
ipfs config --json Swarm.EnableHolePunching true

if [ -n "${ANNOUNCE_IP}" ]; then
  ipfs config --json Addresses.Announce "[
    \"/ip4/${ANNOUNCE_IP}/tcp/4001\",
    \"/ip4/${ANNOUNCE_IP}/udp/4001/quic-v1\",
    \"/ip4/${ANNOUNCE_IP}/udp/4001/quic-v1/webtransport\"
  ]"
fi

exec ipfs daemon --migrate
