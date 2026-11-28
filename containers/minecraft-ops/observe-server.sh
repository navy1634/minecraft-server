#!/bin/sh
set -eu

LOG_FILE=/data/logs/latest.log

while [ ! -f "${LOG_FILE}" ]; do
  sleep 2
done

if [ ! -r /var/run/secrets/minecraft-discord/webhook-url ]; then
  echo "Discord webhook Secret is absent; Discord notifications are disabled." >&2
  exec tail -n 0 -f "${LOG_FILE}" >/dev/null
fi

tail -n 0 -f "${LOG_FILE}" | while IFS= read -r line; do
  case "${line}" in
    *" joined the game")
      player_name=${line##*: }
      player_name=${player_name% joined the game}
      case "${player_name}" in
        ''|*[!A-Za-z0-9_]*)
          continue
          ;;
      esac
      if [ "${#player_name}" -gt 16 ]; then
        continue
      fi
      /usr/local/bin/notify-discord "${player_name} がログインしました。"
      ;;
    *" left the game")
      player_name=${line##*: }
      player_name=${player_name% left the game}
      case "${player_name}" in
        ''|*[!A-Za-z0-9_]*)
          continue
          ;;
      esac
      if [ "${#player_name}" -gt 16 ]; then
        continue
      fi
      /usr/local/bin/notify-discord "${player_name} がログアウトしました。"
      ;;
  esac
done
