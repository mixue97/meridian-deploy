# Meridian — Install Guide (Step-by-Step)

Guide ini bahasa pemula. Lo cukup ngikutin urut, copy-paste command, gak perlu ngerti detail teknisnya. Total waktu: **~1 jam** (kalau lancar) sampai bot running di production.

> ⚠️ **Sebelum mulai:** baca `README.md` (sebelah file ini) dulu buat pemahaman umum operasi. Guide ini fokus install-nya doang.

---

## Phase 0 — Bahan-bahan (siapin SEBELUM SSH ke VPS)

Bikin semua akun ini di laptop/HP lo dulu. Catat semua keys di notes app temporary.

### 0.1 Solana Wallet (BURNER baru)
1. Install Phantom Wallet: https://phantom.app
2. Klik "Create New Wallet" → tulis seed phrase di kertas (12 kata)
3. Set password
4. Klik nama wallet di kanan atas → "Add / Connect Wallet" → "Create New Wallet"
5. Beri nama "Meridian-Burner" — **WAJIB wallet baru, jangan reuse main wallet lo**
6. Copy public address (string panjang, ~44 karakter)
7. Klik 3-titik di address → "Show Private Key" → copy base58 string-nya. Simpen sebentar.

### 0.2 Fund wallet dgn 2.1 SOL
1. Beli SOL di exchange (Binance/Indodax/dll), atau transfer dari main wallet lo
2. Withdraw 2.1 SOL ke address `Meridian-Burner` lo
3. Verifikasi balance: buka https://solscan.io/account/<ALAMAT_LO>

### 0.3 Helius API Key
1. Sign up: https://dashboard.helius.dev
2. Verifikasi email
3. Dashboard → "API Keys" → copy API key
4. Endpoint URL bakal: `https://mainnet.helius-rpc.com/?api-key=<KEY_LO>`

### 0.4 Minimax API Key (lo udah punya plan Starter $10)
1. Login: https://www.minimax.io/platform (atau dashboard developer Minimax tempat lo subscribe)
2. Cari menu "API Keys" / "Tokens"
3. Generate atau copy existing key

### 0.5 OpenRouter API Key (fallback)
1. Sign up: https://openrouter.ai
2. Top up min $5 (lo bilang udah)
3. Settings → "API Keys" → "Create Key" → copy

### 0.6 Telegram Bot
1. Di Telegram lo, search **@BotFather**, klik Start
2. Kirim `/newbot`
3. Nama bot: `Meridian Monitor` (bebas)
4. Username bot: `<unik>_meridian_bot` (harus end dgn `_bot`)
5. BotFather kasih token format: `123456:ABC...`. **Copy token-nya.**

### 0.7 Telegram Chat ID
1. Di Telegram, search **@userinfobot**, klik Start
2. Bot kasih response berisi "Id: 123456789" — itu chat ID lo. Copy.

### 0.8 Optional — first message ke bot lo
1. Search bot lo (`<unik>_meridian_bot`), klik Start
2. Kirim sembarang message ("hi") — biar bot tau lo dan bisa reply ke chat lo

---

## Phase 1 — VPS Setup (~10 menit)

SSH ke VPS Falkenstein lo:

```bash
ssh user@your-vps-ip
```

### 1.1 Clone repo deploy ini

```bash
cd ~
git clone https://github.com/mixue97/meridian-deploy
cd meridian-deploy
```

(Atau download zip → upload via scp → unzip — sama aja.)

### 1.2 Run installer

```bash
bash scripts/install.sh
```

Script ini bakal:
- Install Node.js 20, tmux, jq, chrony
- Clone Meridian (yunus-0x/meridian) ke `~/meridian`
- npm install dependencies
- Copy `user-config.json` ke `~/meridian/`
- Copy `.env.example` ke `~/meridian/.env` (kalau belum ada)

Tunggu sampe selesai (~3-5 menit). Kalau ada error, screenshot & kirim ke gw.

---

## Phase 2 — Isi Secrets (~5 menit)

```bash
nano ~/meridian/.env
```

Ganti SEMUA placeholder `PASTE_..._HERE` dgn value yg lo siapin di Phase 0:

| Field | Isi dgn |
|---|---|
| `WALLET_PRIVATE_KEY` | Private key Phantom dari 0.1 |
| `WALLET_ADDRESS` | Public address Phantom dari 0.1 |
| `RPC_URL` | `https://mainnet.helius-rpc.com/?api-key=<HELIUS_KEY_LO>` (ganti bagian akhir) |
| `HELIUS_API_KEY` | Key dari 0.3 |
| `LLM_API_KEY` | **Minimax key dari 0.4** |
| `LLM_BASE_URL` | Biarin `https://api.minimax.io/v1` (default Minimax) |
| `LLM_MODEL` | Biarin `MiniMax-M2.7` |
| `OPENROUTER_API_KEY` | OpenRouter key dari 0.5 (fallback, isi tetap walaupun primary Minimax) |
| `TELEGRAM_BOT_TOKEN` | Token dari 0.6 |
| `TELEGRAM_CHAT_ID` | Chat ID dari 0.7 |
| `DRY_RUN` | Biarin `true` dulu |

Simpan: `Ctrl+O` → Enter → `Ctrl+X`.

Verify (file gak ada placeholder lagi):
```bash
grep -c PASTE_ ~/meridian/.env  # harus output: 0
```

---

## Phase 3 — Dry-Run Validation (~30 menit)

Pastiin agent jalan sehat di simulation mode dulu, sebelum spend real money.

### 3.1 Start dry-run

```bash
cd ~/meridian
npm run dev
```

Bot bakal:
- Connect ke Solana RPC
- Fetch trending pools dari Meteora
- Run screener (pilih kandidat pool berdasar config lo)
- Run management (kalau ada posisi — di dry-run, simulasi)
- Output reasoning ke terminal

### 3.2 Apa yg lo cek (selama 15-30 menit run pertama)

✅ **Bagus kalau lo liat:**
- "screening cycle started", "evaluating pool: ...", "candidate selected: ..."
- "MiniMax-M2.7" muncul di log (LLM jalan)
- "DRY_RUN=true, skipping onchain tx" atau pesan serupa
- Chat Telegram lo dapet message dari bot Meridian (cycle reports)
- Bot listen lo bisa kirim `/status` di Telegram, dapet reply

❌ **Stop & debug kalau lo liat:**
- "Insufficient balance" → cek balance wallet via `solscan.io`
- "RPC error" / "rate limit" → cek RPC_URL benar, Helius key valid
- "401 Unauthorized" / "Invalid API key" → cek MINIMAX/OPENROUTER key
- "TELEGRAM_BOT_TOKEN required" → cek format token
- Bot crash dgn stack trace → screenshot & kirim ke gw

### 3.3 Stop dry-run

`Ctrl+C` di terminal yg jalanin `npm run dev`. Atau buka terminal lain & kill via PID.

---

## Phase 4 — Live Mode + Monitoring (~10 menit)

### 4.1 Setup cron monitoring (sekali aja, idempotent)

```bash
cd ~/meridian-deploy
bash monitoring/install-cron.sh
```

Cron yg di-install:
- **Hourly balance check** — kirim balance + bot status ke Telegram
- **Every 15min low-balance alert** — kalau SOL < 0.1, alert (dgn cooldown 4 jam)
- **Daily summary 23:00 UTC (07:00 WIB)** — ringkasan harian + delta

Verify:
```bash
crontab -l | grep meridian-monitor
```

### 4.2 Test monitoring scripts manual

```bash
bash ~/meridian-deploy/monitoring/balance-monitor.sh
```

Lo HARUS dapet message di Telegram dari bot lo. Kalau gak dapet:
- Cek `TELEGRAM_BOT_TOKEN` & `TELEGRAM_CHAT_ID` benar
- Cek lo udah `/start` ke bot lo (Phase 0.8)
- Cek `/tmp/meridian-monitor.log` buat error

### 4.3 Switch ke live mode

```bash
nano ~/meridian/.env
# ubah DRY_RUN=true jadi DRY_RUN=false
# Ctrl+O, Enter, Ctrl+X
```

### 4.4 Start bot di tmux (auto-resume kalau lo disconnect SSH)

```bash
cd ~/meridian-deploy
bash scripts/start.sh
```

Akan output PID + reminder commands.

### 4.5 Verify bot running

```bash
bash scripts/status.sh
```

Harus liat "session 'meridian' RUNNING (pid=...)" + 30 baris terakhir log.

### 4.6 Tail log live (optional)

```bash
bash scripts/logs.sh
```

`Ctrl+C` buat keluar (gak kill bot — cuma stop tail).

---

## Phase 5 — Hari pertama monitoring

24 jam pertama, lo cek aktif:
- Telegram notif tiap jam masuk?
- Posisi pertama dibuka? (check Meteora portfolio: https://app.meteora.ag/portfolio + connect wallet)
- Bot crash atau tetep running? (`bash scripts/status.sh`)
- PnL positif atau negatif? (daily summary kasih delta 24h)

Hari 2-7:
- Average 1-3 posisi open simultaneously, sebagian close dgn profit (TP +5%) atau loss (SL -15%) atau OOR
- Total PnL bulan pertama: target $30-90 (realistic)

---

## Troubleshooting Cepat

| Problem | Solusi |
|---|---|
| `bash: npm: command not found` | `install.sh` belum jalan, atau Node install gagal — re-run |
| `tmux: command not found` | Re-run `install.sh` (yg install tmux) |
| `Error: WALLET_PRIVATE_KEY required` | Ada placeholder belum diisi di .env |
| `Insufficient SOL` | Top up wallet lo, min 2 SOL |
| `RPC error 429` | Helius free tier abis, tunggu 1 jam atau upgrade |
| Telegram gak nyampe | Cek bot token + chat ID, pastiin lo udah `/start` ke bot |
| Bot stuck / gak respon | `bash scripts/stop.sh && bash scripts/start.sh` (restart) |
| **PANIC** | `bash monitoring/emergency-stop.sh` (kill bot + alert) lalu close manual via app.meteora.ag |

---

## Next: baca `README.md`

Setelah install selesai, baca `README.md` buat:
- Operasi harian (start/stop/status/logs/restart)
- REPL commands (`/status`, `/positions`, `/close-all`, dll)
- Cara scale up modal kalau lo udah comfortable
- Backup wallet & disaster recovery
