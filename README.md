# 🏛️ Sentuh Tanahku AI — Senta

> Asisten virtual layanan pertanahan BPN berbasis RAG (Retrieval-Augmented Generation)

**Senta** membantu masyarakat memahami layanan pertanahan — sertifikasi tanah, hak tanggungan,
balik nama, PNBP, dan prosedur lainnya — berdasarkan dokumen SOP dan regulasi resmi BPN.

| App | Teknologi | Dokumentasi |
|---|---|---|
| [`apps/api`](apps/api/) | FastAPI · Postgres + pgvector · Gemini embedding · fallback chain LLM gratis | [README](apps/api/README.md) |
| [`apps/web`](apps/web/) | Next.js 16 · Auth.js · Drizzle · Tailwind | [README](apps/web/README.md) |

Tidak ada model AI yang berjalan di server — embedding dan LLM dipanggil lewat API
([ADR-0001](docs/adr/0001-tanpa-model-ai-di-server.md)).

## 🚀 Menjalankan (Docker, disarankan)

```bash
cp .env.example .env   # isi POSTGRES_PASSWORD, AUTH_SECRET, SENTA_API_KEY, GEMINI_API_KEYS, ...
make up                # build & jalankan db + api + web
make seed              # isi knowledge base (121 dokumen)
```

- Web: http://localhost:3000
- API (Swagger): http://localhost:8000/docs
- Daftar perintah: `make help`
- Deploy ke server dev: [docs/DEPLOYMENT.md](docs/DEPLOYMENT.md)

## 📐 Arsitektur singkat

```
[Warga] → web (Next.js) ──X-API-Key──▶ api (FastAPI) ──▶ Postgres + pgvector
                                          │
                       ┌──────────────────┼────────────────────┐
                       ▼                  ▼                    ▼
              Gemini embedding    bge-m3 (cadangan,     LLM gratis (fallback chain:
              (utama)             Cloudflare)           OpenRouter, Gemini, Groq, Cloudflare…)
```

1. Pertanyaan di-embed (Gemini 768 dim; cadangan bge-m3).
2. Cari 3 dokumen KB termirip (cosine similarity > 0.5).
3. Prompt = persona Senta + riwayat + dokumen + pertanyaan.
4. Model di [`llm_chain.toml`](apps/api/config/llm_chain.toml) dicoba berurutan (circuit breaker + batas 45 dtk).
5. Jawaban + daftar sumber/dasar hukum.

Detail: [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md)

## 📦 Struktur repository

```
.
├── apps/
│   ├── api/                 # Backend FastAPI (paket app/, config/, db/, scripts/, tests/)
│   └── web/                 # Frontend Next.js
├── docs/                    # ROADMAP, ARCHITECTURE, DEPLOYMENT, KNOWLEDGE-BASE, adr/, research/, audits/
├── infra/postgres/init/     # Script init Postgres (membuat database web)
├── .github/workflows/       # CI (test, lint, typecheck, docker) + keep-alive
├── docker-compose.yml       # Full stack lokal / server dev
├── Makefile                 # Perintah harian (make help)
├── .env.example             # Template konfigurasi Docker
├── CLAUDE.md                # Konteks untuk sesi Claude Code
└── README.md
```

## 🛠️ Development

- Status & rencana: [docs/ROADMAP.md](docs/ROADMAP.md) · Keputusan: [docs/adr/](docs/adr/)
- Isi knowledge base: [docs/KNOWLEDGE-BASE.md](docs/KNOWLEDGE-BASE.md)
- CI: pytest + ruff (API), typecheck + lint (web), validasi compose + build image
- Kerjakan di branch; push ke `main` auto-deploy ke produksi lama (Render + Vercel)

## 📄 Lisensi

[Apache License 2.0](LICENSE). Frontend diturunkan dari [vercel/ai-chatbot](https://github.com/vercel/ai-chatbot)
(Apache 2.0). Data dan dokumen SOP bersumber dari regulasi resmi BPN.
