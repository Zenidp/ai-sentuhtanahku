# Perintah harian Senta. Jalankan `make` atau `make help` untuk daftar.
.DEFAULT_GOAL := help
COMPOSE := docker compose

.PHONY: help up down restart build logs ps seed kb-add kb-export psql test-api health llm-status reset-db

help: ## Tampilkan daftar perintah
	@grep -E '^[a-zA-Z_-]+:.*?## ' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-12s\033[0m %s\n", $$1, $$2}'

up: ## Build & jalankan semua service (db, api, web)
	$(COMPOSE) up -d --build

down: ## Hentikan semua service (data DB tetap aman di volume)
	$(COMPOSE) down

restart: ## Muat ulang api & web (setelah edit .env atau llm_chain.toml)
	@# `compose restart` TIDAK membaca ulang .env → container dibuat ulang.
	$(COMPOSE) up -d --force-recreate --no-deps api web

build: ## Build ulang image tanpa menjalankan
	$(COMPOSE) build

logs: ## Ikuti log semua service (Ctrl+C untuk keluar)
	$(COMPOSE) logs -f --tail=100

ps: ## Status service
	$(COMPOSE) ps

seed: ## Isi/selaraskan KB dari apps/api/data/kb_snapshot.json
	$(COMPOSE) exec api python scripts/seed_kb.py

kb-add: ## Tambah dokumen KB: make kb-add FILE=data/kb_baru.json [ARGS=--commit]
	@test -n "$(FILE)" || (echo "Pakai: make kb-add FILE=data/kb_baru.json [ARGS=--commit]" && exit 1)
	$(COMPOSE) cp apps/api/$(FILE) api:/app/$(FILE)
	$(COMPOSE) exec api python scripts/tambah_kb.py $(FILE) $(ARGS)

kb-export: ## Export KB dari DB ke data/kb_snapshot.json (lalu commit)
	$(COMPOSE) exec api python scripts/export_kb.py
	$(COMPOSE) cp api:/app/data/kb_snapshot.json apps/api/data/kb_snapshot.json

psql: ## Buka psql ke database KB
	$(COMPOSE) exec db psql -U $${POSTGRES_USER:-senta} -d senta_kb

health: ## Cek kesehatan api & db
	@curl -fsS http://127.0.0.1:$${API_PORT:-8000}/health && echo
	@curl -fsS http://127.0.0.1:$${API_PORT:-8000}/health/db && echo

llm-status: ## Status fallback chain LLM (butuh SENTA_API_KEY di .env)
	@. ./.env && curl -fsS -H "X-API-Key: $$SENTA_API_KEY" http://127.0.0.1:$${API_PORT:-8000}/llm/status | python3 -m json.tool

test-api: ## Jalankan test unit API (butuh apps/api/.venv)
	cd apps/api && .venv/bin/pytest -q && .venv/bin/ruff check .

reset-db: ## HAPUS seluruh data DB lokal (volume) — minta konfirmasi
	@read -p "Yakin hapus SEMUA data DB lokal? ketik 'hapus': " a && [ "$$a" = "hapus" ] && $(COMPOSE) down -v
