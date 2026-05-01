#!/usr/bin/env bash
# logs.sh — follow Meridian log live
set -euo pipefail

MERIDIAN_DIR="${MERIDIAN_DIR:-$HOME/meridian}"
LOG_FILE="$MERIDIAN_DIR/meridian.log"

if [[ ! -f "$LOG_FILE" ]]; then
  printf 'no log at %s yet\n' "$LOG_FILE" >&2
  exit 1
fi

exec tail -F "$LOG_FILE"
