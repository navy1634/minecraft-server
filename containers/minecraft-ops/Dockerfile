FROM alpine:3.22 AS kubectl-builder

ARG KUBECTL_VERSION=1.36.6

RUN apk add --no-cache ca-certificates curl \
    && curl -fsSLo /usr/local/bin/kubectl "https://dl.k8s.io/release/v${KUBECTL_VERSION}/bin/linux/amd64/kubectl" \
    && curl -fsSLo /tmp/kubectl.sha256 "https://dl.k8s.io/release/v${KUBECTL_VERSION}/bin/linux/amd64/kubectl.sha256" \
    && printf '%s  %s\n' "$(cat /tmp/kubectl.sha256)" /usr/local/bin/kubectl | sha256sum -c - \
    && chmod 0555 /usr/local/bin/kubectl

FROM alpine:3.22

RUN apk add --no-cache ca-certificates curl findutils jq tar tzdata

ENV TZ=Asia/Tokyo

COPY --from=kubectl-builder /usr/local/bin/kubectl /usr/local/bin/kubectl
COPY in-cluster.sh /usr/local/bin/in-cluster
COPY notify-discord.sh /usr/local/bin/notify-discord
COPY observe-server.sh /usr/local/bin/observe-server
COPY start-server.sh /usr/local/bin/start-server
COPY stop-server.sh /usr/local/bin/stop-server
COPY backup-server.sh /usr/local/bin/backup-server

RUN chmod 0555 \
    /usr/local/bin/in-cluster \
    /usr/local/bin/notify-discord \
    /usr/local/bin/observe-server \
    /usr/local/bin/start-server \
    /usr/local/bin/stop-server \
    /usr/local/bin/backup-server

USER 1000:1000

ENTRYPOINT ["/usr/local/bin/in-cluster"]
