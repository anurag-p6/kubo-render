FROM ipfs/kubo:v0.33.2

ENV IPFS_PROFILE=server

RUN ipfs init --profile=server && \
    ipfs config Addresses.API "/ip4/0.0.0.0/tcp/5001" && \
    ipfs config Addresses.Gateway "/ip4/0.0.0.0/tcp/8080" && \
    ipfs config --json API.HTTPHeaders.Access-Control-Allow-Origin '["*"]' && \
    ipfs config --json API.HTTPHeaders.Access-Control-Allow-Methods '["PUT","POST","GET"]' && \
    ipfs config --json API.HTTPHeaders.Access-Control-Allow-Headers '["Authorization","Content-Type"]'

EXPOSE 5001 8080

CMD ["ipfs", "daemon", "--migrate"]