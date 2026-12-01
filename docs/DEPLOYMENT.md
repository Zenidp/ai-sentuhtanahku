# Panduan Deployment

Dua jalur yang hidup berdampingan selama transisi:

| Jalur | Status | Isi |
|---|---|---|
| **A. Docker Compose** (lokal & server dev) | baru — branch `feat/docker-local` | db + api + web dalam satu mesin |
| **B. Render + Vercel + Supabase + Neon** | produksi lama (branch `main`) | tetap jalan sampai diputuskan pindah |

---

## A. Docker Compose (lokal / server dev)

### Prasyarat
Docker Engine + Compose v2, `make`, akses internet keluar (Gemini, OpenRouter, Groq, Cloudflare, …).
Tidak butuh GPU — tidak ada model AI di server ([ADR-0001](adr/0001-tanpa-model-ai-di-server.md)).

### Langkah
```bash
git clone <repo> && cd ai-sentuhtanahku
cp .env.example .env
#  - POSTGRES_PASSWORD, AUTH_SECRET, SENTA_API_KEY → nilai acak (openssl rand -base64 32)
#  - GEMINI_API_KEYS (wajib) + kunci provider LLM lain yang dimiliki
#  - CLOUDFLARE_ACCOUNT_ID/API_TOKEN → LLM Cloudflare + embedding cadangan bge-m3
#  - DB_PORT bila 5432 sudah terpakai di mesin itu
make up        # build + jalankan; web-migrate membuat tabel web otomatis
make seed      # isi KB (121 dokumen, ±80 dtk)
make health    # {"status":"ok"} + {"db":"reachable"}
make llm-status
```
Buka `http://<host>:3000` (atau `WEB_PORT`).

### Yang diekspos
| Service | Port | Keterangan |
|---|---|---|
| web | `0.0.0.0:${WEB_PORT:-3000}` | satu-satunya yang publik |
| api | `127.0.0.1:${API_PORT:-8000}` | hanya lokal (Swagger `/docs`); web memanggil via jaringan Docker |
| db | `127.0.0.1:${DB_PORT:-5432}` | hanya lokal (psql/tools) |

### Untuk server dev — sebelum dibuka ke orang lain
1. **Reverse proxy + HTTPS** (Caddy/Nginx/Traefik) di depan port web. Cookie sesi otomatis
   memakai mode secure bila proxy mengirim `X-Forwarded-Proto: https`.
2. **Backup DB** terjadwal, mis. `docker compose exec db pg_dumpall -U senta > backup.sql`
   (belum diotomasi — lihat ROADMAP).
3. Pastikan `.env` hanya bisa dibaca pemilik (`chmod 600 .env`).
4. Update: `git pull && make up` (image dibangun ulang, data DB tetap di volume `senta_db-data`).
5. Ubah urutan model LLM: edit `apps/api/config/llm_chain.toml` → `make restart`
   (folder `config/` di-mount ke container, tidak perlu build ulang).

### Troubleshooting
| Gejala | Cek |
|---|---|
| `port is already allocated` | Ganti `DB_PORT`/`API_PORT`/`WEB_PORT` di `.env` |
| Chat: "mesin AI Senta lagi ada kendala (kode 502)" | `make logs` → cari `[chat]`/`[fallback]`; `make llm-status` |
| Chat: kode 401 | `SENTA_API_KEY` web ≠ api (keduanya dari `.env` yang sama → jalankan `make up` ulang) |
| Login/guest redirect terus | Akses lewat https tanpa proxy yang mengirim `X-Forwarded-Proto`, atau `AUTH_SECRET` berubah |
| KB kosong / jawaban "belum dapet bocoran" untuk semua | `make seed` belum dijalankan |
| `make seed` gagal embedding | Kuota/key Gemini — cek `GEMINI_API_KEYS` |
| Semua key Gemini mati lama (502 untuk pertanyaan baru) | Mode darurat: `EMBEDDING_FALLBACK=bge` di `.env` → `make seed` → `make restart`. Kembalikan ke `none` setelah Gemini pulih |

---

## B. Produksi lama — Render + Vercel

### Backend — Render
| Setting | Nilai |
|---|---|
| Root Directory | `apps/api` |
| Build Command | `pip install -r requirements.txt` |
| Start Command | `uvicorn main:app --host 0.0.0.0 --port $PORT` (tetap sama; `main.py` kini shim) |

### Frontend — Vercel
Root Directory `apps/web`, Framework Next.js. Env: `AUTH_SECRET`, `POSTGRES_URL`,
`REDIS_URL` (opsional), `BLOB_READ_WRITE_TOKEN` (opsional).

### ⚠️ Checklist WAJIB sebelum merge `feat/docker-local` → `main`
Merge ke `main` langsung auto-deploy. Kode baru **tidak lagi memakai** `SUPABASE_URL`/`SUPABASE_KEY`.
1. Render → Environment:
   - `DATABASE_URL` = connection string Supabase (Project Settings → Database → *Session pooler*,
     ganti `[YOUR-PASSWORD]`). Skema lama kompatibel; kolom baru ditambah otomatis oleh
     `scripts/seed_kb.py` / `tambah_kb.py` (atau jalankan `db/schema.sql` sekali di SQL editor).
   - `SENTA_API_KEY` = nilai acak.
   - Kunci provider tetap; `SAMBANOVA/CEREBRAS/NVIDIA/SCALEWAY/MISTRAL` boleh dibiarkan (nonaktif di chain).
2. Vercel → Environment: `SENTA_API_KEY` (sama dengan Render). `SENTA_API_URL` boleh kosong
   (default URL Render).
3. Setelah deploy: `curl https://ai-sentuhtanahku-api.onrender.com/health/db` dan uji chat di UI.
4. Workflow `keepalive.yml` tetap memanggil `/health/db` — masih relevan selama Supabase dipakai.

### Uptime / keep-alive (selama Supabase dipakai)
- `/health/db` sengaja murah (1 baris, tanpa LLM). Workflow [keepalive.yml](../.github/workflows/keepalive.yml)
  memanggilnya tiap 3 hari (Supabase free tier pause setelah ~7 hari idle), retry 5× jeda 30 dtk.
- GitHub menonaktifkan scheduled workflow di repo yang 60 hari tanpa aktivitas → pasang monitor
  eksternal (mis. UptimeRobot ke `/health/db`, interval 60 menit) sebagai lapis kedua.

### Triase produksi lama saat `/api/chat` 502
| Langkah | Perintah | Artinya |
|---|---|---|
| 1 | `curl .../test-provider/gemini` | Gagal → masalah key Gemini (embedding wajib Gemini) |
| 2 | `curl .../health/db` | Gemini OK tapi ini 503 → Supabase ter-pause (REST balas HTTP 521 Cloudflare). Jalankan workflow Keep-alive manual, tunggu ±30 dtk |

Setelah branch baru di-merge, `/test-provider` butuh header `X-API-Key`.
