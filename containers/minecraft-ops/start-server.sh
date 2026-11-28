#!/bin/sh
set -eu

kubectl -n minecraft scale statefulset/minecraft --replicas=1
/usr/local/bin/notify-discord "Minecraftサーバーの起動を開始しました。"
