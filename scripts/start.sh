#!/usr/bin/env bash
# =============================================================================
# start.sh — launch Meridian di tmux detached session.
# Aman di-run berkali-kali, refuse start kalau sudah jalan.
# =============================================================================
set -euo pipefail

MERIDIAN_DIR="${MERIDIAN_DIR:-$HOME/meridian}"
SESSION="meridian"
LOG_FILE="$MERIDIAN_DIR/meridian.log"

log()  { printf '\033[1;36m[start]\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[start]\033[0m %s\n' "$*"; }
die()  { printf '\033[1;31m[start]\033[0m %s\n' "$*" >&2; exit 1; }

# ---- pre-flight ------------------------------------------------------------
[[ -d "$MERIDIAN_DIR" ]]            || die "$MERIDIAN_DIR not found - run install.sh first"
[[ -f "$MERIDIAN_DIR/.env" ]]        || die "$MERIDIAN_DIR/.env missing"
[[ -f "$MERIDIAN_DIR/user-config.json" ]] || die "$MERIDIAN_DIR/user-config.json missing"
command -v tmux >/dev/null 2>&1     || die "tmux not installed"
command -v node >/dev/null 2>&1     || die "node not installed"
[[ -d "$MERIDIAN_DIR/node_modules" ]] || die "node_modules missing - run 'npm install' or install.sh"

if tmux has-session -t "$SESSION" 2>/dev/null; then
  die "tmux session '$SESSION' already running - stop with scripts/stop.sh first"
fi

# ---- env sanity (without echoing secrets) ----------------------------------
# shellcheck disable=SC1090
set -a; . "$MERIDIAN_DIR/.env"; set +a

[[ "${WALLET_PRIVATE_KEY:-}" != "PASTE_BASE58_PRIVATE_KEY_HERE" && -n "${WALLET_PRIVATE_KEY:-}" ]] \
  || die "WALLET_PRIVATE_KEY belum diisi di .env"
[[ "${RPC_URL:-}" =~ ^https?:// ]] \
  || die "RPC_URL belum diisi (Helius mainnet RPC) di .env"
if [[ "${LLM_API_KEY:-}" == "PASTE_MINIMAX_API_KEY_HERE" || -z "${LLM_API_KEY:-}" ]]; then
  if [[ "${OPENROUTER_API_KEY:-}" == "PASTE_OPENROUTER_API_KEY_HERE" || -z "${OPENROUTER_API_KEY:-}" ]]; then
    die "Either LLM_API_KEY (Minimax) or OPENROUTER_API_KEY harus diisi di .env"
  fi
  warn "LLM_API_KEY kosong - bot akan pakai OPENROUTER_API_KEY (fallback)"
fi
[[ "${TELEGRAM_BOT_TOKEN:-}" != "PASTE_BOT_TOKEN_HERE" && -n "${TELEGRAM_BOT_TOKEN:-}" ]] \
  || warn "TELEGRAM_BOT_TOKEN kosong - lo gak bakal dapet notifikasi Telegram"

case "${DRY_RUN:-true}" in
  true|1|yes)  log "DRY_RUN=true (simulasi, gak kirim onchain)" ;;
  false|0|no)  warn "DRY_RUN=false - LIVE TRADING. Real money. CTRL+C di 5 detik buat batalin..."
               sleep 5 ;;
  *) die "DRY_RUN harus 'true' atau 'false', bukan '${DRY_RUN}'" ;;
esac

# ---- archive previous log --------------------------------------------------
if [[ -f "$LOG_FILE" ]]; then
  mv "$LOG_FILE" "$LOG_FILE.$(date -u +%Y%m%dT%H%M%SZ)"
  log "archived previous log"
fi

# ---- spawn -----------------------------------------------------------------
log "starting tmux session '$SESSION'..."
tmux new-session -d -s "$SESSION" -x 220 -y 50 \
  "cd $MERIDIAN_DIR && npm start 2>&1 | tee '$LOG_FILE'"

sleep 1
if ! tmux has-session -t "$SESSION" 2>/dev/null; then
  die "tmux session died immediately - check $LOG_FILE"
fi

pid=$(tmux list-panes -t "$SESSION" -F '#{pane_pid}' | head -n1)
log "tmux session started, pid=${pid:-?}"
log ""
log " status :  bash scripts/status.sh"
log " logs   :  bash scripts/logs.sh"
log " stop   :  bash scripts/stop.sh"
log " attach :  tmux attach -t $SESSION   (Ctrl+B then D buat detach)"
