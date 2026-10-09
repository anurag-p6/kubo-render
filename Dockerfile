FROM ipfs/kubo:v0.42.0

ENV IPFS_PATH=/data/ipfs

COPY start.sh /start.sh

USER root
RUN chmod +x /start.sh && mkdir -p /data/ipfs && chmod -R 777 /data/ipfs

EXPOSE 5001 8080 4001/tcp 4001/udp

ENTRYPOINT ["/start.sh"]