#!/bin/sh
set -eu

kubectl -n minecraft scale statefulset/minecraft --replicas=0

if [ -n "$(kubectl -n minecraft get pods --selector=app.kubernetes.io/name=minecraft,app.kubernetes.io/component=server -o name)" ]; then
  kubectl -n minecraft wait \
    --for=delete pod \
    --selector=app.kubernetes.io/name=minecraft,app.kubernetes.io/component=server \
    --timeout="${SERVER_STOP_TIMEOUT:-20m}"
fi

/usr/local/bin/notify-discord "Minecraftサーバーを停止しました。"
