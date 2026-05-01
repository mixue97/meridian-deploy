#!/usr/bin/env bash
# =============================================================================
# lib.sh — shared helpers buat monitoring scripts.
# Source-able dari script lain. Gak boleh di-execute langsung.
# =============================================================================

MERIDIAN_DIR="${MERIDIAN_DIR:-$HOME/meridian}"
ENV_FILE="$MERIDIAN_DIR/.env"
STATE_DIR="${STATE_DIR:-$HOME/.meridian-monitor}"
mkdir -p "$STATE_DIR"

# ---- load .env (without echoing) -------------------------------------------
if [[ -f "$ENV_FILE" ]]; then
  set -a
  # shellcheck disable=SC1090
  . "$ENV_FILE"
  set +a
else
  printf '[lib] %s missing\n' "$ENV_FILE" >&2
  return 1 2>/dev/null || exit 1
fi

: "${RPC_URL:?RPC_URL not set in .env}"
: "${WALLET_ADDRESS:?WALLET_ADDRESS not set in .env}"
: "${TELEGRAM_BOT_TOKEN:=}"
: "${TELEGRAM_CHAT_ID:=}"

LAMPORTS_PER_SOL=1000000000

# ---- send Telegram ---------------------------------------------------------
tg_send() {
  local text="$1"
  if [[ -z "$TELEGRAM_BOT_TOKEN" || -z "$TELEGRAM_CHAT_ID" ]]; then
    printf '[lib] tg_send: TELEGRAM_BOT_TOKEN or TELEGRAM_CHAT_ID empty - skip\n' >&2
    return 0
  fi
  curl -fsS --max-time 10 \
    -X POST "https://api.telegram.org/bot${TELEGRAM_BOT_TOKEN}/sendMessage" \
    -d "chat_id=${TELEGRAM_CHAT_ID}" \
    --data-urlencode "text=${text}" \
    -d "parse_mode=Markdown" \
    -d "disable_web_page_preview=true" \
    >/dev/null 2>&1 || \
    printf '[lib] tg_send failed (network?)\n' >&2
}

# ---- get SOL balance (in SOL, decimal) -------------------------------------
get_sol_balance() {
  local resp lamports
  resp=$(curl -fsS --max-time 10 -X POST "$RPC_URL" \
    -H 'Content-Type: application/json' \
    -d "{\"jsonrpc\":\"2.0\",\"id\":1,\"method\":\"getBalance\",\"params\":[\"$WALLET_ADDRESS\"]}" 2>/dev/null) || {
      echo "rpc_error"
      return 1
    }
  lamports=$(echo "$resp" | jq -r '.result.value // empty' 2>/dev/null)
  if [[ -z "$lamports" || "$lamports" == "null" ]]; then
    echo "rpc_error"
    return 1
  fi
  awk -v L="$lamports" -v D="$LAMPORTS_PER_SOL" 'BEGIN{printf "%.4f", L/D}'
}

# ---- check tmux session ----------------------------------------------------
is_bot_running() {
  tmux has-session -t meridian 2>/dev/null
}
