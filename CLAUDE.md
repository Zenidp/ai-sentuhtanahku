# CLAUDE.md — Senta (Sentuh Tanahku AI)

Chatbot RAG layanan pertanahan BPN/Kementerian ATR untuk masyarakat seluruh Indonesia.
Monorepo: `apps/api` (FastAPI) + `apps/web` (Next.js). Bahasa kerja & dokumentasi: **Indonesia**.

## Mulai sesi di sini
1. Baca **[docs/ROADMAP.md](docs/ROADMAP.md)** — status fase, apa yang sedang/akan dikerjakan.
2. Kalau menyentuh arsitektur/keputusan: **[docs/adr/](docs/adr/)** (jangan langgar ADR tanpa ADR baru).
3. Alur sistem: [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).
4. Setelah menyelesaikan pekerjaan: centang/ubah ROADMAP.md, dan tulis ADR bila ada keputusan baru.

## Aturan keras (dari user)
- **Tidak ada model AI di server** — embedding & LLM wajib lewat API gratis. Jangan usulkan
  Ollama/TEI/model lokal. ([ADR-0001](docs/adr/0001-tanpa-model-ai-di-server.md))
- **LLM = model gratis, fallback chain urut terbaik → terendah**, dikonfigurasi di
  `apps/api/config/llm_chain.toml`. Model mati → `enabled = false` + alasan, jangan dihapus.
- **Embedding: Gemini `gemini-embedding-001` (768) = acuan TUNGGAL** + cache pertanyaan di Postgres.
  bge-m3 (Cloudflare, kolom `embedding_bge`) hanya mode darurat `EMBEDDING_FALLBACK=bge`, default `none`.
  Semua kalibrasi/evaluasi mengacu ke Gemini. ([ADR-0005](docs/adr/0005-gemini-embedding-acuan-tunggal.md))
- **Commit message: JANGAN pakai trailer `Co-Authored-By`.**
- Kerjakan di branch, jangan langsung di `main` — push ke `main` auto-deploy ke Render & Vercel.
- Repo **publik**: jangan pernah commit secret. `.env` di-gitignore; pakai `.env.example`.

## Perintah
```bash
make up / make down / make logs / make ps   # Docker full stack (db, api, web)
make seed                                   # isi KB dari apps/api/data/kb_snapshot.json
make llm-status                             # status fallback chain + circuit breaker
make kb-add FILE=data/x.json ARGS=--commit  # tambah dokumen KB
make kb-export                              # DB → kb_snapshot.json (lalu commit)
make test-api                               # pytest + ruff (butuh apps/api/.venv)
cd apps/web && pnpm exec tsc --noEmit -p tsconfig.ci.json   # typecheck web
```
Lokal (mesin user): web http://127.0.0.1:3300 · API http://127.0.0.1:8000/docs · DB 127.0.0.1:5433.
Port 3000 & 5432 dipakai service lain milik user → `.env` berisi `WEB_PORT=3300`, `DB_PORT=5433`.
JANGAN pakai port 3000 untuk Senta di mesin ini.

## Peta kode
- `apps/api/app/` — `main.py` (route+auth), `config.py` (semua env), `db.py` (pgvector),
  `embedding.py`, `llm.py` (chain+circuit breaker), `prompt.py` (persona), `redact.py`.
- `apps/api/main.py` hanya shim (`uvicorn main:app` di Render tetap jalan).
- `apps/api/scripts/` — `seed_kb.py`, `tambah_kb.py`, `export_kb.py`; `legacy/` jangan dipakai.
- `apps/web/app/(chat)/api/chat/route.ts` — jembatan web → API (`SENTA_API_URL`, `SENTA_API_KEY`).
  Sebagian besar sisa template Vercel (artifact, model selector, weather) belum dibersihkan (Fase 4).
- `docker-compose.yml`, `Makefile`, `infra/postgres/init/` — orkestrasi lokal/dev.

## Gotcha yang sudah pernah menggigit
- `google-genai` baru default ke API `v1` → alias `*-latest` 404. Client dipaksa `api_version="v1beta"`.
- API Gemini menolak timeout < 10 dtk (400 "Minimum allowed deadline is 10s") → `GEMINI_MIN_TIMEOUT_MS`.
- API sengaja **1 worker** (`WEB_CONCURRENCY=1`): status circuit breaker ada di memori proses.
  Multi-worker = tiap worker belajar sendiri & `/llm/status` menipu.
- Key provider di `.env` root disalin dari env Render (1 Des 2026) → lokal & produksi BERBAGI kuota
  (OpenRouter free 50 req/hari, Gemini 1 key). Gemini 3.x Flash sering 503/429.
- `docker compose restart` tidak membaca ulang `.env` → pakai `make restart` (force-recreate).
- Supabase free tier ter-pause setelah ~7 hari idle (produksi lama) → 502; ada `keepalive.yml`.
- Model gratis cepat berubah (1 Des 2026: 25 dari 29 model lama mati). Cek: `make llm-status`,
  `/test-provider/{provider}/{model}`, dan [riset terakhir](docs/research/2026-12-01-model-ai-gratis.md).
- Cookie Auth.js: `proxy.ts` menentukan `secureCookie` dari protokol request — jangan
  dikembalikan ke `!isDevelopmentEnvironment` (deploy http akan redirect loop).

## Status produksi (per 1 Des 2026)
Produksi masih versi lama: Render (API, Supabase REST) + Vercel (web, Neon). Branch
`feat/docker-local` memindahkan ke Postgres via `DATABASE_URL`. Sebelum merge ke `main`
WAJIB isi `DATABASE_URL` (connection string Supabase) + `SENTA_API_KEY` di Render dan
`SENTA_API_URL`/`SENTA_API_KEY` di Vercel — checklist di [docs/DEPLOYMENT.md](docs/DEPLOYMENT.md).
