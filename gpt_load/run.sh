#!/bin/sh
set -eu

OPTIONS_FILE="/data/options.json"
PERSIST_DIR="/data/gpt-load"

mkdir -p "$PERSIST_DIR"
chown -R 10001:10001 "$PERSIST_DIR"
chmod 0700 "$PERSIST_DIR"

get_opt() {
  if [ -f "$OPTIONS_FILE" ]; then
    jq -r --arg k "$1" '.[$k] // empty' "$OPTIONS_FILE"
  fi
}

export HOST="0.0.0.0"
export PORT="3001"
export DATA_DIR="$PERSIST_DIR"

TIMEZONE="$(get_opt timezone)"
export TZ="${TIMEZONE:-Asia/Tokyo}"

LOG_LEVEL_VAL="$(get_opt log_level)"
export LOG_LEVEL="${LOG_LEVEL_VAL:-info}"

LOG_FORMAT_VAL="$(get_opt log_format)"
export LOG_FORMAT="${LOG_FORMAT_VAL:-text}"

AUTH_KEY_VAL="$(get_opt auth_key)"
if [ -n "$AUTH_KEY_VAL" ]; then
  export AUTH_KEY="$AUTH_KEY_VAL"
fi

ENCRYPTION_KEY_VAL="$(get_opt encryption_key)"
if [ -n "$ENCRYPTION_KEY_VAL" ]; then
  export ENCRYPTION_KEY="$ENCRYPTION_KEY_VAL"
fi

HTTP_PROXY_VAL="$(get_opt http_proxy)"
if [ -n "$HTTP_PROXY_VAL" ]; then
  export HTTP_PROXY="$HTTP_PROXY_VAL"
fi

HTTPS_PROXY_VAL="$(get_opt https_proxy)"
if [ -n "$HTTPS_PROXY_VAL" ]; then
  export HTTPS_PROXY="$HTTPS_PROXY_VAL"
fi

NO_PROXY_VAL="$(get_opt no_proxy)"
if [ -n "$NO_PROXY_VAL" ]; then
  export NO_PROXY="$NO_PROXY_VAL"
fi

if [ -f "$OPTIONS_FILE" ]; then
  jq -r '.extra_env[]? // empty' "$OPTIONS_FILE" | while IFS= read -r line; do
    [ -z "$line" ] && continue
    case "$line" in
      *=*)
        k="${line%%=*}"
        v="${line#*=}"
        case "$k" in
          ''|*[!A-Za-z0-9_]*|[0-9]*)
            echo "[addon] Skipping invalid extra_env key: $k" >&2
            ;;
          *)
            echo "export ${k}=$(printf '%s' "$v" | sed "s/'/'\\\\''/g; s/^/'/; s/\$/'/")"
            ;;
        esac
        ;;
    esac
  done > /tmp/extra_env.sh
  # shellcheck disable=SC1091
  . /tmp/extra_env.sh
  rm -f /tmp/extra_env.sh
fi

echo "[addon] Starting GPT-Load (DATA_DIR=$DATA_DIR, PORT=$PORT, TZ=$TZ, LOG_LEVEL=$LOG_LEVEL)"
exec su-exec 10001:10001 /app/gpt-load
