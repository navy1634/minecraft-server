#!/bin/sh
set -eu

SERVICE_ACCOUNT_DIR=/var/run/secrets/kubernetes.io/serviceaccount
KUBECONFIG_PATH=/tmp/kubeconfig

: "${KUBERNETES_SERVICE_HOST:?Kubernetes service host is missing}"
KUBERNETES_API_PORT="${KUBERNETES_SERVICE_PORT_HTTPS:-${KUBERNETES_SERVICE_PORT:-443}}"

if [ ! -r "${SERVICE_ACCOUNT_DIR}/token" ] || [ ! -r "${SERVICE_ACCOUNT_DIR}/ca.crt" ]; then
  echo "The Kubernetes service account token or CA certificate is not mounted." >&2
  exit 1
fi

umask 077
cat > "${KUBECONFIG_PATH}" <<EOF
apiVersion: v1
kind: Config
clusters:
- name: in-cluster
  cluster:
    certificate-authority: ${SERVICE_ACCOUNT_DIR}/ca.crt
    server: https://${KUBERNETES_SERVICE_HOST}:${KUBERNETES_API_PORT}
contexts:
- name: in-cluster
  context:
    cluster: in-cluster
    user: in-cluster
    namespace: minecraft
current-context: in-cluster
users:
- name: in-cluster
  user:
    tokenFile: ${SERVICE_ACCOUNT_DIR}/token
EOF

export KUBECONFIG="${KUBECONFIG_PATH}"
exec "$@"
