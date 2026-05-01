#!/usr/bin/env bash
# =============================================================================
# install-cron.sh — register cron jobs untuk monitoring.
# Idempotent: aman di-run berkali-kali, gak duplikat.
# =============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LOG_FILE="/tmp/meridian-monitor.log"

log() { printf '\033[1;36m[cron]\033[0m %s\n' "$*"; }

# ---- check executables -----------------------------------------------------
chmod +x "$SCRIPT_DIR"/balance-monitor.sh \
         "$SCRIPT_DIR"/daily-summary.sh \
         "$SCRIPT_DIR"/low-balance-alert.sh \
         "$SCRIPT_DIR"/emergency-stop.sh

# ---- build crontab entries -------------------------------------------------
TAG="# meridian-monitor (managed by install-cron.sh)"
ENTRIES=$(cat <<EOF
$TAG
0 * * * * $SCRIPT_DIR/balance-monitor.sh >>$LOG_FILE 2>&1
*/15 * * * * $SCRIPT_DIR/low-balance-alert.sh >>$LOG_FILE 2>&1
0 23 * * * $SCRIPT_DIR/daily-summary.sh >>$LOG_FILE 2>&1
EOF
)

# ---- merge ke crontab user yg jalanin script ini --------------------------
existing=$(crontab -l 2>/dev/null || true)
# strip baris managed lama
filtered=$(echo "$existing" | awk -v tag="$TAG" '
  $0 == tag { skip = 1; next }
  skip && /meridian-monitor/ { next }
  skip && !/meridian-monitor/ { skip = 0 }
  { print }
')

# tulis ulang dgn entries baru
new=$(printf '%s\n%s\n' "$filtered" "$ENTRIES")
echo "$new" | grep -v '^[[:space:]]*$' | crontab -

log "cron registered. current crontab:"
crontab -l | sed 's/^/  /'
log ""
log "log file: $LOG_FILE"
log "uninstall: crontab -e   (delete baris meridian-monitor)"
