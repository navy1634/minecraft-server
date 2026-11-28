#!/bin/sh
set -eu

BACKUP_RETENTION_GENERATIONS="${BACKUP_RETENTION_GENERATIONS:-}"
case "${BACKUP_RETENTION_GENERATIONS}" in
  ''|*[!0-9]*)
    echo "BACKUP_RETENTION_GENERATIONS must be a positive integer." >&2
    exit 1
    ;;
esac
case "${BACKUP_RETENTION_GENERATIONS}" in
  *[1-9]*)
    ;;
  *)
    echo "BACKUP_RETENTION_GENERATIONS must be a positive integer." >&2
    exit 1
    ;;
esac

if [ -n "$(kubectl -n minecraft get pods --selector=app.kubernetes.io/name=minecraft,app.kubernetes.io/component=server -o name)" ]; then
  kubectl -n minecraft wait \
    --for=delete pod \
    --selector=app.kubernetes.io/name=minecraft,app.kubernetes.io/component=server \
    --timeout="${SERVER_STOP_TIMEOUT:-20m}"
fi

BACKUP_NAME="minecraft-server-$(date +%Y%m%d-%H%M%S).tar.gz"
BACKUP_PATH="/backup/${BACKUP_NAME}"
TEMP_BACKUP_PATH="${BACKUP_PATH}.tmp"

tar \
  --exclude=./logs \
  --exclude=./crash-reports \
  --exclude=./.cache \
  -czf "${TEMP_BACKUP_PATH}" \
  -C /data \
  .

mv "${TEMP_BACKUP_PATH}" "${BACKUP_PATH}"

find /backup -maxdepth 1 -type f -name 'minecraft-server-*.tar.gz' -printf '%f\n' \
  | LC_ALL=C sort -r \
  | awk -v keep="${BACKUP_RETENTION_GENERATIONS}" 'NR > keep' \
  | while IFS= read -r BACKUP_TO_DELETE; do
      rm -- "/backup/${BACKUP_TO_DELETE}"
    done
