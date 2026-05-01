#!/usr/bin/env bash
# stop.sh — kill Meridian tmux session
set -euo pipefail
SESSION="meridian"
log() { printf '\033[1;36m[stop]\033[0m %s\n' "$*"; }

if tmux has-session -t "$SESSION" 2>/dev/null; then
  tmux kill-session -t "$SESSION"
  log "session '$SESSION' killed"
else
  log "session '$SESSION' not running"
fi
