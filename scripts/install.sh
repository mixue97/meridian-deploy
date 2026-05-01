#!/usr/bin/env bash
# =============================================================================
# install.sh — one-shot installer untuk Meridian di VPS Ubuntu/Debian.
#
# Yg dilakuin:
#   1. apt update + install: curl, ca-certificates, tmux, chrony, jq, git, unzip
#   2. Install Node.js 20 (kalau belum)
#   3. Enable chrony (NTP sync)
#   4. Clone yunus-0x/meridian ke ~/meridian (kalau belum ada)
#   5. npm install di ~/meridian
#   6. Copy user-config.json + .env.example ke ~/meridian/
#   7. Reminder buat lo isi .env
#
# Cara pake (di VPS lo):
#   bash install.sh
# =============================================================================
set -euo pipefail

DEPLOY_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
MERIDIAN_DIR="${MERIDIAN_DIR:-$HOME/meridian}"

log()  { printf '\033[1;36m[install]\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[install]\033[0m %s\n' "$*"; }
die()  { printf '\033[1;31m[install]\033[0m %s\n' "$*" >&2; exit 1; }

if [[ "$EUID" -eq 0 ]]; then
  SUDO=""
else
  SUDO="sudo"
fi

# ---- 1. apt packages -------------------------------------------------------
log "installing apt packages..."
$SUDO apt-get update -qq
$SUDO apt-get install -y -qq curl ca-certificates tmux chrony jq git unzip bc

# ---- 2. Node.js 20 ---------------------------------------------------------
need_node=1
if command -v node >/dev/null 2>&1; then
  ver=$(node --version 2>/dev/null | sed 's/^v//')
  major=${ver%%.*}
  if [[ "$major" -ge 18 ]]; then
    log "node v$ver already installed"
    need_node=0
  fi
fi

if [[ "$need_node" -eq 1 ]]; then
  log "installing Node.js 20..."
  curl -fsSL https://deb.nodesource.com/setup_20.x | $SUDO -E bash -
  $SUDO apt-get install -y -qq nodejs
fi

log "node    = $(node --version)"
log "npm     = $(npm --version)"

# ---- 3. NTP sync -----------------------------------------------------------
log "enabling chrony..."
$SUDO systemctl enable --now chrony >/dev/null 2>&1 || \
  $SUDO systemctl enable --now chronyd >/dev/null 2>&1 || \
  warn "chrony service not found"

# ---- 4. Clone Meridian -----------------------------------------------------
if [[ ! -d "$MERIDIAN_DIR" ]]; then
  log "cloning yunus-0x/meridian to $MERIDIAN_DIR..."
  git clone https://github.com/yunus-0x/meridian "$MERIDIAN_DIR"
else
  log "$MERIDIAN_DIR already exists - pulling latest..."
  (cd "$MERIDIAN_DIR" && git pull --ff-only) || warn "git pull failed (uncommitted changes?)"
fi

# ---- 5. npm install --------------------------------------------------------
log "running npm install in $MERIDIAN_DIR..."
(cd "$MERIDIAN_DIR" && npm install --no-audit --no-fund)

# ---- 6. Apply our config ---------------------------------------------------
log "applying our user-config.json..."
cp -v "$DEPLOY_DIR/configs/user-config.json" "$MERIDIAN_DIR/user-config.json"

if [[ ! -f "$MERIDIAN_DIR/.env" ]]; then
  log "copying .env template (you'll fill it next)..."
  cp -v "$DEPLOY_DIR/configs/.env.example" "$MERIDIAN_DIR/.env"
else
  warn "$MERIDIAN_DIR/.env already exists - keeping it. Manually merge changes from configs/.env.example if needed."
fi

# ---- 7. Done ---------------------------------------------------------------
log "============================================================="
log " install done. Next steps:"
log ""
log "   1. Edit secrets:"
log "        nano $MERIDIAN_DIR/.env"
log ""
log "   2. Verify config makes sense:"
log "        cat $MERIDIAN_DIR/user-config.json | jq ."
log ""
log "   3. Dry-run validation (gak deploy beneran):"
log "        cd $MERIDIAN_DIR && npm run dev"
log "      Biarkan jalan 30-60 menit, baca log, pastikan agent reasoning masuk akal."
log ""
log "   4. Live mode:"
log "        Ubah DRY_RUN=false di .env"
log "        bash $DEPLOY_DIR/scripts/start.sh"
log ""
log "   5. Setup monitoring + cron (sekali aja):"
log "        bash $DEPLOY_DIR/monitoring/install-cron.sh"
log "============================================================="
