#!/bin/sh
set -u

if [ "$#" -ne 1 ]; then
  echo "Usage: notify-discord MESSAGE" >&2
  exit 2
fi

WEBHOOK_FILE=/var/run/secrets/minecraft-discord/webhook-url

if [ ! -r "${WEBHOOK_FILE}" ]; then
  exit 0
fi

webhook_url=$(cat "${WEBHOOK_FILE}")

if [ -z "${webhook_url}" ]; then
  exit 0
fi

case "${webhook_url}" in
  https://discord.com/api/webhooks/*)
    webhook_path=${webhook_url#https://discord.com/api/webhooks/}
    ;;
  https://discordapp.com/api/webhooks/*)
    webhook_path=${webhook_url#https://discordapp.com/api/webhooks/}
    ;;
  *)
    echo "Discord webhook URL must use a Discord HTTPS webhook endpoint." >&2
    exit 0
    ;;
esac

webhook_id=${webhook_path%%/*}
webhook_token=${webhook_path#*/}
case "${webhook_id}" in
  ''|*[!0-9]*)
    echo "Discord webhook URL has an invalid endpoint path." >&2
    exit 0
    ;;
esac
case "${webhook_token}" in
  ''|*/*|*[!A-Za-z0-9._-]*)
    echo "Discord webhook URL has an invalid endpoint path." >&2
    exit 0
    ;;
esac

curl_config="url = \"${webhook_url}\""
unset webhook_url
unset webhook_id webhook_path webhook_token
payload=$(jq -n --arg content "$1" '{content: $content, allowed_mentions: {parse: []}}')

if ! printf '%s\n' "${curl_config}" | curl --config - \
  --fail \
  --silent \
  --max-time 10 \
  --output /dev/null \
  --header 'Content-Type: application/json' \
  --data-binary "${payload}" \
  2>/dev/null; then
  echo "Discord notification could not be sent." >&2
fi

unset curl_config payload
