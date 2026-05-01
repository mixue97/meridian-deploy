#!/usr/bin/env bash
# status.sh — quick session + log check
set -euo pipefail

MERIDIAN_DIR="${MERIDIAN_DIR:-$HOME/meridian}"
SESSION="meridian"
LOG_FILE="$MERIDIAN_DIR/meridian.log"
N="${1:-30}"

log() { printf '\033[1;36m[status]\033[0m %s\n' "$*"; }

if tmux has-session -t "$SESSION" 2>/dev/null; then
  pid=$(tmux list-panes -t "$SESSION" -F '#{pane_pid}' | head -n1)
  log "session '$SESSION' RUNNING (pid=${pid:-?})"
else
  log "session '$SESSION' NOT RUNNING"
fi

if [[ -f "$LOG_FILE" ]]; then
  log "last $N lines from $LOG_FILE:"
  echo "----------------------------------------------------------------------"
  tail -n "$N" "$LOG_FILE"
  echo "----------------------------------------------------------------------"
else
  log "no log at $LOG_FILE yet"
fi
