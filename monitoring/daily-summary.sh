#!/usr/bin/env bash
# =============================================================================
# daily-summary.sh — kirim ringkasan harian ke Telegram (terutama PnL).
# Cron: 1x/hari jam 23:00 UTC (07:00 WIB):
#   0 23 * * * /home/USER/meridian-deploy/monitoring/daily-summary.sh >>/tmp/meridian-monitor.log 2>&1
# =============================================================================
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=/dev/null
. "$SCRIPT_DIR/lib.sh"

bal=$(get_sol_balance)
[[ "$bal" == "rpc_error" ]] && bal="?"

# Save balance ke daily snapshot
TODAY=$(date -u +'%Y-%m-%d')
SNAP_FILE="$STATE_DIR/balance-$TODAY.txt"
echo "$bal" > "$SNAP_FILE"

# Cari snapshot kemarin buat compare
YESTERDAY=$(date -u -d 'yesterday' +'%Y-%m-%d' 2>/dev/null || date -u -v-1d +'%Y-%m-%d')
PREV_SNAP="$STATE_DIR/balance-$YESTERDAY.txt"
if [[ -f "$PREV_SNAP" ]]; then
  prev=$(cat "$PREV_SNAP")
  delta=$(awk -v a="$bal" -v b="$prev" 'BEGIN{printf "%+.4f", a-b}')
  delta_pct=$(awk -v a="$bal" -v b="$prev" 'BEGIN{ if (b+0 == 0) print "n/a"; else printf "%+.2f%%", (a-b)/b*100 }')
else
  delta="(no baseline yesterday)"
  delta_pct=""
fi

if is_bot_running; then bot_status="RUNNING"; else bot_status="STOPPED"; fi

# Tail terakhir log untuk konteks
LOG_TAIL=""
if [[ -f "$MERIDIAN_DIR/meridian.log" ]]; then
  LOG_TAIL=$(tail -n 5 "$MERIDIAN_DIR/meridian.log" 2>/dev/null | sed 's/[`*_\[\]]/ /g' | head -c 800 || true)
fi

ts=$(date -u +'%Y-%m-%d %H:%M UTC')
msg="*[Meridian] Daily Summary*\n\
\`time\`     : ${ts}\n\
\`bot\`      : *${bot_status}*\n\
\`balance\`  : *${bal} SOL*\n\
\`24h Δ\`    : ${delta} SOL ${delta_pct}\n\
\`address\`  : \`${WALLET_ADDRESS:0:8}...${WALLET_ADDRESS: -4}\`\n"

if [[ -n "$LOG_TAIL" ]]; then
  msg="${msg}\n*last log lines:*\n\`\`\`\n${LOG_TAIL}\n\`\`\`"
fi

tg_send "$msg"
