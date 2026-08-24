# Panduan Deployment (Monorepo)

Sistem ini terdiri dari dua deployment yang membaca **repository yang sama** namun folder berbeda (fitur *Root Directory* di Render & Vercel).

## 1. Backend — Render

Di dashboard Render → service `ai-sentuhtanahku-api` → **Settings**:

| Setting | Nilai |
|---|---|
| Repository | repo monorepo ini |
| Branch | `main` |
| **Root Directory** | `apps/api` |
| Build Command | `pip install -r requirements.txt` |
| Start Command | `uvicorn main:app --host 0.0.0.0 --port $PORT` |

Environment variables (Settings → Environment): lihat [apps/api/.env.example](../apps/api/.env.example). Minimal: `SUPABASE_URL`, `SUPABASE_KEY`, `GEMINI_API_KEYS`. Semakin banyak API key provider yang diisi, semakin kuat fallback chain-nya.

> 💡 Dengan Root Directory `apps/api`, Render hanya akan rebuild ketika ada perubahan di folder tersebut.

> ✅ Root Directory sudah diset ke `apps/api` (15 Jul 2026); shim transisi di root repo sudah dihapus.

## 2. Frontend — Vercel

Di dashboard Vercel → project `ai-sentuhtanahku-ui` → **Settings → General**:

| Setting | Nilai |
|---|---|
| Repository | repo monorepo ini |
| **Root Directory** | `apps/web` |
| Framework Preset | Next.js |
| Install Command | `pnpm install` (default) |

Environment variables: `AUTH_SECRET`, `POSTGRES_URL`, `REDIS_URL`, `BLOB_READ_WRITE_TOKEN`, dan AI Gateway key — lihat [apps/web/.env.example](../apps/web/.env.example).

## 3. Migrasi dari dua repo ke monorepo — ✅ SELESAI (15 Jul 2026)

Riwayat git kedua repo lama sudah digabung penuh ke repo ini, dan seluruh langkah finalisasi sudah dilakukan:

1. ✅ Branch monorepo di-merge ke `main`.
2. ✅ Vercel menunjuk ke repo ini, Root Directory = `apps/web`.
3. ✅ Render Root Directory = `apps/api`.
4. ✅ Repo lama `ai-sentuhtanahku-ui` diarsipkan (read-only).

## 4. Uptime / keep-alive

- Endpoint `GET /health/db` sengaja murah (query 1 baris ke Supabase, tanpa LLM) — arahkan cron/uptime monitor ke sana untuk mencegah Supabase free tier ter-pause (~7 hari idle).
- Workflow [.github/workflows/keepalive.yml](../.github/workflows/keepalive.yml) memanggil endpoint itu tiap 3 hari (margin 2× terhadap ambang 7 hari). Bisa juga dipicu manual dari tab **Actions → Keep-alive → Run workflow** kalau chatbot mendadak 502.
- Workflow-nya retry 5× dengan jeda 30 detik. Ini bukan sekadar toleransi error: kalau Supabase sudah terlanjur ke-pause, request pertama justru berfungsi sebagai *wake-up call* dan baru berhasil di percobaan berikutnya. Sekalian menutupi cold start Render free tier (~50 detik).
- Script [apps/api/scripts/set_render_gemini_keys.py](../apps/api/scripts/set_render_gemini_keys.py) dapat dipakai untuk memutar/menyetel `GEMINI_API_KEYS` di Render via API tanpa membuka dashboard.

> ⚠️ **Batas yang tidak bisa ditutup workflow ini:** GitHub otomatis menonaktifkan *scheduled workflow* di repo yang **60 hari tanpa aktivitas** (ada email peringatan sebelum itu, dan bisa diaktifkan lagi lewat tab Actions). Kalau repo diperkirakan menganggur selama itu, pasang monitor eksternal sebagai lapis kedua — UptimeRobot tier gratis sudah cukup: HTTP(s) monitor ke `https://ai-sentuhtanahku-api.onrender.com/health/db`, interval 60 menit. Monitor eksternal juga menjaga service Render tetap hangat, yang workflow 3-harian tidak lakukan.

### Triase saat `/api/chat` balas 502

Gejala di UI sama persis untuk dua sebab yang berbeda, jadi cek keduanya sebelum mengutak-atik apa pun:

| Langkah | Perintah | Artinya |
|---|---|---|
| 1 | `curl .../test-provider/gemini` | Kalau **gagal** → masalah di API key Gemini. Embedding hanya bisa Gemini, jadi kalau Gemini tumbang seluruh chat mati walau 8 provider LLM lain sehat. |
| 2 | `curl .../health/db` | Kalau Gemini 200 tapi ini **503** → Supabase ke-pause. |

Ciri khas Supabase ke-pause: query langsung ke `SUPABASE_URL/rest/v1/<tabel>` balas **HTTP 521 dari Cloudflare** ("Web server is down"). Menyesatkan karena `auth/v1/health` tetap 200 dan `rest/v1/` tetap 401 — project tampak "setengah hidup". Penanganannya cukup jalankan workflow Keep-alive secara manual lalu tunggu ~30 detik; tidak ada yang perlu di-deploy ulang.
