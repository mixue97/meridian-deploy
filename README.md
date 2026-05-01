# Meridian Deploy — Operations Runbook

> Deployment toolkit (config preset + monitoring scripts + runbook) untuk
> **[Meridian](https://github.com/yunus-0x/meridian)** by **[@yunus-0x](https://github.com/yunus-0x)**.
> Bot itself is yunus's work (MIT-licensed). This toolkit cuma wrapper buat
> deploy + monitor di VPS.

Repo ini berisi config + scripts buat menjalankan **Meridian** (autonomous Meteora DLMM agent dari [yunus-0x](https://github.com/yunus-0x/meridian)) di VPS, plus monitoring layer terpisah.

> 🆕 Pemula? Baca [`INSTALL.md`](./INSTALL.md) dulu buat step-by-step install. README ini fokus operasi setelah install selesai.

---

## TL;DR

```bash
# install (sekali aja)
cd ~/meridian-deploy
bash scripts/install.sh
nano ~/meridian/.env                                # isi semua secrets

# monitoring cron (sekali aja)
bash monitoring/install-cron.sh

# operasi harian
bash scripts/start.sh                               # spawn tmux session
bash scripts/status.sh                              # cek running + tail log
bash scripts/logs.sh                                # follow log live
bash scripts/stop.sh                                # kill session
bash monitoring/emergency-stop.sh                   # PANIC button
```

---

## Apa Itu Meridian?

Autonomous agent yg:
1. **Screen** trending Meteora DLMM pools tiap 30 menit, pakai LLM (Minimax M2.7 di config kita) buat scoring
2. **Open** posisi LP di pool terbaik (max 4 posisi paralel × 0.4 SOL = 1.6 SOL exposure)
3. **Manage** posisi tiap 10 menit: claim fees, rebalance kalau out-of-range, close kalau hit stop-loss/take-profit
4. **Learn** dari posisi yg udah close (Darwin scoring) — pool yg historically profitable di-boost

**Modal**: 2 SOL (~$165) — 1.6 SOL deployed + 0.4 SOL gas reserve.
**Target realistic**: $30-90/bulan profit (bukan $20/hari — lihat `INSTALL.md`).

---

## Arsitektur

```
~/meridian-deploy/             <- repo ini (config + scripts + monitoring)
  configs/
    user-config.json           <- Meridian risk preset (4 posisi × 0.4 SOL, SL -15%, TP +5%)
    .env.example               <- env template
  scripts/
    install.sh                 <- one-shot installer
    start.sh / stop.sh         <- tmux session control
    status.sh / logs.sh        <- status & tailing
  monitoring/
    lib.sh                     <- shared helpers (Telegram, RPC)
    balance-monitor.sh         <- cron hourly: balance + bot status -> Telegram
    daily-summary.sh           <- cron 23:00 UTC: ringkasan harian + delta 24h
    low-balance-alert.sh       <- cron 15min: alert kalau SOL < threshold
    emergency-stop.sh          <- PANIC: close + kill + alert
    install-cron.sh            <- register cron jobs

~/meridian/                    <- repo Meridian (auto-cloned by install.sh)
  user-config.json             <- symlink/copy dari ~/meridian-deploy/configs/
  .env                         <- secrets (lo isi sendiri)
  meridian.log                 <- log dari tmux session
  ...
```

---

## Konfigurasi Bot (`configs/user-config.json`)

Settings utama yg gw tune buat budget 2 SOL:

| Field | Value | Kenapa |
|---|---|---|
| `deployAmountSol` | `0.4` | Tiap posisi pake 0.4 SOL (~$33) |
| `maxPositions` | `4` | Max 4 posisi paralel = 1.6 SOL exposure |
| `gasReserve` | `0.4` | Sisa 0.4 SOL buat gas + buffer |
| `stopLossPct` | `-15` | Auto-close kalau loss 15% (~0.06 SOL = $5/posisi) |
| `takeProfitPct` | `5` | Take profit di +5% |
| `trailingTakeProfit` | `true` | Trailing stop biar gak miss naik kalau posisi lagi profit |
| `outOfRangeWaitMinutes` | `20` | Tunggu max 20 menit OOR sebelum close |
| `strategy` | `"bid_ask"` | Barbell distribution (best buat range trading) |
| `category` | `"trending"` | Default Meridian — pool yg lagi hot |
| `blockedLaunchpads` | `["pump.fun"]` | Skip ultra-degen pump.fun memes |
| `minTokenAgeHours` | `6` | Skip token yg baru launch < 6 jam |
| `screeningModel` / `managementModel` / `generalModel` | `"MiniMax-M2.7"` | Pakai allowance Minimax lo |
| `llmBaseUrl` | `https://api.minimax.chat/v1` | Endpoint Minimax (OpenAI-compatible) |
| `dryRun` | `true` | Simulasi mode — flip ke `false` di .env (DRY_RUN=false) buat live |

**Risk math:** worst case (semua posisi kena stop-loss) = `4 × 15% × 0.4 = 0.24 SOL` (~$20, 12% portfolio). Live to fight another day.

---

## Operasi Harian

### Start bot
```bash
cd ~/meridian-deploy
bash scripts/start.sh
```
- Validate `.env` (refuse start kalau placeholder belum diisi)
- Spawn `npm start` di tmux session bernama `meridian`
- Log ke `~/meridian/meridian.log`

### Cek status
```bash
bash scripts/status.sh           # default tail 30 lines
bash scripts/status.sh 100       # tail 100 lines
```
Output:
```
[status] session 'meridian' RUNNING (pid=12345)
[status] last 30 lines from /home/ubuntu/meridian/meridian.log:
... log lines ...
```

### Tail log live
```bash
bash scripts/logs.sh
```
`Ctrl+C` buat keluar tail (bot tetep running).

### Stop bot
```bash
bash scripts/stop.sh
```
Kill tmux session. **Posisi onchain TETAP open** — manage manual via Meteora UI atau restart bot.

### Restart bot
```bash
bash scripts/stop.sh && bash scripts/start.sh
```

### Attach ke tmux REPL (interactive chat)
```bash
tmux attach -t meridian
```
Lo masuk ke session bot. Bisa ngetik command:
- `/status` — show open positions + bot stats
- `/screen` — force screening cycle now
- `/manage` — force management cycle now
- `/positions` — list open positions detail
- `/close <position-address>` — close 1 posisi
- `/close-all` — close semua posisi
- `/learn` — show Darwin scoring stats
- `/help` — list semua commands

**Detach (keluar tanpa kill bot)**: `Ctrl+B` lalu `D`.

> ⚠️ **JANGAN** `Ctrl+C` di tmux — itu kill bot. Pake `Ctrl+B D` buat detach aman.

---

## Telegram Commands (chat dgn bot Meridian)

Bot Meridian punya Telegram support built-in. Setelah `.env` lo isi token + chat ID, lo bisa chat command-command di atas via Telegram. Sintaks sama (`/status`, `/positions`, dll).

**Bonus dari monitoring layer kita:**
- Tiap jam: balance + bot status auto-push
- Tiap 15 menit: low-balance alert kalau SOL < threshold
- Tiap 23:00 UTC: daily summary + 24h delta

---

## Emergency Procedures

### Bot stuck / gak respond
```bash
bash scripts/stop.sh && bash scripts/start.sh
```

### PANIC (close semua posisi + kill bot)
```bash
bash monitoring/emergency-stop.sh
```
Yg dilakuin:
1. Kirim alert "panic triggered" ke Telegram
2. Send `/close-all` ke REPL bot, tunggu 30 detik
3. Kill tmux session
4. Send confirmation + balance ke Telegram

⚠️ **Panic doesn't guarantee onchain close.** Kalau bot crash sebelum close-all jalan, lo HARUS close manual:
1. Buka https://app.meteora.ag/portfolio
2. Connect wallet `Meridian-Burner` lo (paste seed phrase di Phantom yg sama)
3. Liat list posisi open → klik tiap posisi → "Close Position"
4. Confirm di Phantom

### Wallet ke-drain / private key bocor
1. Run `bash monitoring/emergency-stop.sh` segera
2. Buat wallet baru fresh
3. Transfer sisa SOL via Phantom ke wallet baru manualnya (kalau sempat)
4. Update `WALLET_PRIVATE_KEY` + `WALLET_ADDRESS` di `.env`
5. Restart bot dgn wallet baru

### Server reboot / VPS down
1. SSH balik ke VPS lo setelah server up
2. `bash ~/meridian-deploy/scripts/status.sh` — biasanya bot udah ke-kill (tmux session hilang setelah reboot)
3. `bash ~/meridian-deploy/scripts/start.sh` — restart
4. Monitoring cron auto-resume

> 💡 **Tip**: bikin systemd service biar auto-start setelah reboot. Belum gw setup di scripts ini — kalau lo butuh, ping gw, gw bikinin.

---

## Scaling Up

Setelah lo prove the system 2-4 minggu (consistent positive PnL):

### Phase 2 (5 SOL = ~$400)
Edit `~/meridian/user-config.json`:
```json
"deployAmountSol": 0.6,
"maxPositions": 6,
"gasReserve": 0.6
```
Total exposure: 3.6 SOL deployed + 0.6 reserve = 4.2 SOL min wallet.
Restart bot: `bash scripts/stop.sh && bash scripts/start.sh`

### Phase 3 (10+ SOL)
```json
"deployAmountSol": 1.0,
"maxPositions": 8,
"gasReserve": 1.0
```

Plus consider:
- Set `solMode: true` kalau lo cuma mau SOL/X pairs (skip stablecoin pairs)
- Lower `stopLossPct` to `-10` kalau lo confident strategy
- Higher `takeProfitPct` to `7-10` kalau market lagi trending

---

## Cost Tracking

| Item | Estimate per bulan |
|---|---|
| Solana gas (~0.0001 SOL × ~200 tx) | ~0.02 SOL = ~$2 |
| Helius RPC (free tier) | $0 |
| Minimax API ($10 starter plan) | $10 |
| OpenRouter fallback (cuma kepake kalau Minimax habis) | $0-5 |
| VPS Falkenstein | (lo udah punya) |
| **Total ops cost** | **~$12-17/bulan** |

Break-even point: **~$15/bulan profit**. Setelah itu net positive.

---

## Backup & Recovery

**Yang WAJIB di-backup (offline):**
- 12-word seed phrase wallet `Meridian-Burner` (tulis di kertas, simpan di laci)
- Backup `.env` ke USB encrypted (atau password manager)

**Recovery skenario:**
- Lupa private key → import seed phrase ke Phantom baru → export PK
- VPS hilang/destroyed → spin up VPS baru → clone meridian-deploy → install.sh → restore .env → restart

**JANGAN backup ke:**
- Cloud (Drive/iCloud/Dropbox) — risiko bocor kalau akun di-hack
- Email — sama
- Plain text file di laptop — sama

---

## Audit Trail

Log files yg bisa lo review:
- `~/meridian/meridian.log` — bot output
- `~/meridian/meridian.log.*` — archived previous runs
- `/tmp/meridian-monitor.log` — output cron monitoring
- `~/.meridian-monitor/balance-YYYY-MM-DD.txt` — daily balance snapshots

Onchain history:
- https://solscan.io/account/<WALLET_ADDRESS> — semua tx wallet lo

Position history (Meteora):
- https://app.meteora.ag/portfolio (connect wallet)

---

## Troubleshooting

### Bot keluar segera setelah start
```bash
bash scripts/status.sh 100        # liat 100 baris terakhir log
```
Common issues:
- `.env` placeholder belum diisi
- `node_modules` korup → `cd ~/meridian && rm -rf node_modules && npm install`
- Disk penuh → `df -h`

### Telegram notifikasi gak masuk
- Cek lo udah `/start` ke bot lo (sekali aja)
- Cek `TELEGRAM_BOT_TOKEN` benar (format: `123456:ABC...`)
- Cek `TELEGRAM_CHAT_ID` benar (cuma angka, no @)
- Test manual: `bash monitoring/balance-monitor.sh` — error log ada?

### "RPC error" / "rate limit"
- Helius free tier: 100K credits/day
- Naikin paid plan ($49/mo) atau spread ke RPC alt:
  - https://www.quicknode.com (free tier)
  - https://triton.one
- Update `RPC_URL` di `.env`, restart bot

### Bot bilang "Insufficient SOL" tapi wallet lo ada SOL
- Cek `WALLET_ADDRESS` di `.env` matches alamat yg lo fund
- Cek di Solscan: https://solscan.io/account/<ADDRESS> — saldo on-chain real
- Restart bot

### Posisi out-of-range terus & gak close
- Default config: `outOfRangeWaitMinutes: 20` — bot tunggu 20 menit OOR sebelum close
- Lo bisa force close: tmux attach → `/close <position>` atau `/close-all`

### Mau debug LLM reasoning
```bash
grep -E '(reasoning|decision|score)' ~/meridian/meridian.log | tail -50
```

---

## Update Bot ke Versi Terbaru

```bash
cd ~/meridian
git pull --ff-only
npm install                                          # in case dependencies changed
cd ~/meridian-deploy
bash scripts/stop.sh && bash scripts/start.sh        # restart
```

---

## Disclaimer

- This is **real money LP-ing in Solana DLMM pools**. Lo bisa loss. Bot bisa salah judgement. Smart contracts bisa bug. Memecoin pools bisa rug-pull.
- Bot ini **not financial advice**. Lo full responsible buat hasil keuangan-nya.
- Default config sudah conservative (max -12% portfolio worst case), tapi tetep ada risk.
- **Backup wallet seed phrase** = wajib. Hilang seed = hilang wallet permanen.

---

## Credits

Bot **Meridian** itself is built and maintained by **[@yunus-0x](https://github.com/yunus-0x)** at [yunus-0x/meridian](https://github.com/yunus-0x/meridian). Released under MIT license.

This repo (`meridian-deploy`) is a **deployment toolkit only** — it does NOT contain Meridian's source code. What's in here:

- Risk preset (`configs/user-config.json`) tuned for 2 SOL budget
- VPS install + tmux operation scripts (`scripts/`)
- Independent Telegram monitoring layer (`monitoring/`)
- Operating runbook + step-by-step install guide

Bot code itself is git-cloned fresh from upstream by `scripts/install.sh`. All design credit, ReAct agent loop, DLMM SDK integration, learning system (Darwin scoring, lessons engine), pool screening logic, etc. = yunus's work.

Massive thanks to him for open-sourcing this 🙏

GLHF 🚀
