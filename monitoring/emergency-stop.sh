#!/usr/bin/env bash
# =============================================================================
# emergency-stop.sh — PANIC button.
#
# Yg dilakuin (urut):
#   1. Kirim alert Telegram "panic triggered"
#   2. Coba close all positions via Meridian REPL command (best effort)
#   3. Kill tmux session (paksa stop bot)
#   4. Confirm via Telegram
#
# CARA PAKE:
#   bash monitoring/emergency-stop.sh
#
# Atau kalau lo udah set Hermes/Telegram listener: trigger via Telegram
# command (lo perlu wiring sendiri di Hermes).
#
# CATATAN: agent Meridian punya command `/close-all` di REPL. Kalau bot stuck
# atau gak respond, tmux kill akan force-stop, tapi posisi onchain TETAP
# OPEN — lo perlu close manual via Meteora UI: https://app.meteora.ag/portfolio
# =============================================================================
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=/dev/null
. "$SCRIPT_DIR/lib.sh"

SESSION="meridian"
ts=$(date -u +'%Y-%m-%d %H:%M UTC')

tg_send "🛑 *[Meridian] EMERGENCY STOP triggered*\n\`time\` : ${ts}\nAttempting to close positions..."

# ---- 1. try close all via REPL ---------------------------------------------
if tmux has-session -t "$SESSION" 2>/dev/null; then
  echo "[panic] sending /close-all to REPL..."
  tmux send-keys -t "$SESSION" "" Enter 2>/dev/null || true
  tmux send-keys -t "$SESSION" "/close-all" Enter 2>/dev/null || true
  echo "[panic] waiting 30s for close-all to execute..."
  sleep 30
fi

# ---- 2. kill tmux ----------------------------------------------------------
if tmux has-session -t "$SESSION" 2>/dev/null; then
  tmux kill-session -t "$SESSION"
  echo "[panic] tmux session killed"
  sess_msg="killed"
else
  echo "[panic] tmux session not running"
  sess_msg="already stopped"
fi

# ---- 3. final balance ------------------------------------------------------
bal=$(get_sol_balance)
[[ "$bal" == "rpc_error" ]] && bal="?"

tg_send "🛑 *[Meridian] PANIC complete*\n\
\`session\`  : ${sess_msg}\n\
\`balance\`  : ${bal} SOL\n\
\n\
*VERIFY MANUALLY*: https://app.meteora.ag/portfolio\n\
Lo perlu close posisi manual kalau ada yg masih open."

echo ""
echo "===== PANIC complete ====="
echo "VERIFY POSITIONS MANUALLY: https://app.meteora.ag/portfolio"
echo "Connect wallet $WALLET_ADDRESS lalu close posisi yg masih open."
