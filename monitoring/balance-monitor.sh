#!/usr/bin/env bash
# =============================================================================
# balance-monitor.sh — kirim status singkat ke Telegram.
# Cron: tiap 1 jam.
#   0 * * * * /home/USER/meridian-deploy/monitoring/balance-monitor.sh >>/tmp/meridian-monitor.log 2>&1
# =============================================================================
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=/dev/null
. "$SCRIPT_DIR/lib.sh"

bal=$(get_sol_balance)
if [[ "$bal" == "rpc_error" ]]; then
  tg_send "[Meridian] RPC error - bisa jadi Helius rate-limit atau RPC_URL salah"
  exit 1
fi

if is_bot_running; then
  bot_status="*RUNNING*"
else
  bot_status="*STOPPED* (cek scripts/status.sh)"
fi

ts=$(date -u +'%Y-%m-%d %H:%M UTC')
msg="*[Meridian]* hourly check\n\
\`time\`     : ${ts}\n\
\`bot\`      : ${bot_status}\n\
\`balance\`  : *${bal} SOL*\n\
\`address\`  : \`${WALLET_ADDRESS:0:8}...${WALLET_ADDRESS: -4}\`"

tg_send "$msg"
