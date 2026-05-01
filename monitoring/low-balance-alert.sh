#!/usr/bin/env bash
# =============================================================================
# low-balance-alert.sh — alert kalau SOL balance < threshold.
# Cooldown supaya gak spam Telegram (default 4 jam).
# Cron: tiap 15 menit:
#   */15 * * * * /home/USER/meridian-deploy/monitoring/low-balance-alert.sh >>/tmp/meridian-monitor.log 2>&1
# =============================================================================
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=/dev/null
. "$SCRIPT_DIR/lib.sh"

THRESHOLD="${LOW_BALANCE_THRESHOLD_SOL:-0.1}"
COOLDOWN_HOURS="${LOW_BALANCE_COOLDOWN_HOURS:-4}"
LOCK="$STATE_DIR/low-balance.lock"

bal=$(get_sol_balance)
if [[ "$bal" == "rpc_error" ]]; then
  exit 0  # silent fail, will retry next cron tick
fi

below=$(awk -v a="$bal" -v t="$THRESHOLD" 'BEGIN{ print (a+0 < t+0) ? "1" : "0" }')

if [[ "$below" != "1" ]]; then
  # balance OK - clear lock supaya alert berikutnya gak ke-cooldown
  rm -f "$LOCK"
  exit 0
fi

# balance below threshold
if [[ -f "$LOCK" ]]; then
  age_sec=$(( $(date +%s) - $(stat -c %Y "$LOCK" 2>/dev/null || stat -f %m "$LOCK") ))
  cooldown_sec=$(( COOLDOWN_HOURS * 3600 ))
  if [[ "$age_sec" -lt "$cooldown_sec" ]]; then
    exit 0  # cooldown active
  fi
fi

# fire alert
ts=$(date -u +'%Y-%m-%d %H:%M UTC')
msg="🚨 *[Meridian] LOW BALANCE*\n\
\`time\`     : ${ts}\n\
\`balance\`  : *${bal} SOL* (threshold ${THRESHOLD} SOL)\n\
\`address\`  : \`${WALLET_ADDRESS}\`\n\
\n\
Action:\n\
- Top up wallet, atau\n\
- Stop bot: \`bash scripts/stop.sh\`"

tg_send "$msg"
touch "$LOCK"
