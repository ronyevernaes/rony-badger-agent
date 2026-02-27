.PHONY: help setup up up-fresh down restart logs logs-openclaw shell-openclaw pull-model list-models status clean up-cloud down-cloud

COMPOSE = docker compose

# ── Project name ──────────────────────────────────────────────────────────────
# Controls container / image / volume / network names (via docker-compose.yml).
#
# Default:                   make setup
# Custom name at setup time: make setup my-awesome-agent
# Override any other target: make up PROJECT_NAME=my-awesome-agent
#
_DEFAULT_PROJECT_NAME := openclaw-at-home

ifeq (setup,$(firstword $(MAKECMDGOALS)))
  _NAME_ARG := $(wordlist 2,$(words $(MAKECMDGOALS)),$(MAKECMDGOALS))
  ifneq ($(_NAME_ARG),)
    PROJECT_NAME ?= $(_NAME_ARG)
    # Declare the name word as a no-op target so Make doesn't fail on it
    $(eval $(_NAME_ARG):;@:)
  else
    PROJECT_NAME ?= $(_DEFAULT_PROJECT_NAME)
  endif
else
  PROJECT_NAME ?= $(_DEFAULT_PROJECT_NAME)
endif
# ─────────────────────────────────────────────────────────────────────────────

help: ## Show this help
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | \
		awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-20s\033[0m %s\n", $$1, $$2}'

setup: ## First-time setup: copy .env.example → .env and pull model (optional: make setup my-name)
	@if [ ! -f .env ]; then \
		cp .env.example .env; \
		sed -i.bak 's/^PROJECT_NAME=.*/PROJECT_NAME=$(PROJECT_NAME)/' .env && rm -f .env.bak; \
		echo "Created .env with PROJECT_NAME=$(PROJECT_NAME)"; \
	else \
		echo ".env already exists – skipping (PROJECT_NAME unchanged)"; \
	fi
	@mkdir -p workspace
	@MODEL=$$(grep -E '^OLLAMA_DEFAULT_MODEL=' .env | cut -d '=' -f2); \
	echo "Pulling model: $$MODEL"; \
	docker model pull $$MODEL
	@echo ""
	@echo "Setup complete! Run: make up"

up: ## Start OpenClaw (uses Docker Model Runner for LLM inference)
	$(COMPOSE) up --build -d
	@echo ""
	@echo "  OpenClaw web UI: http://localhost:18789"

up-fresh: ## Rebuild OpenClaw from scratch (no cache) to pick up latest version
	$(COMPOSE) build --no-cache openclaw
	$(COMPOSE) up -d
	@echo ""
	@echo "  OpenClaw web UI: http://localhost:18789"

up-cloud: ## Start with containerised Ollama (cloud / Linux with GPU)
	OLLAMA_BASE_URL=http://ollama:11434 $(COMPOSE) --profile ollama up --build -d
	@echo ""
	@echo "  OpenClaw web UI: http://localhost:18789"

down: ## Stop OpenClaw (keeps volumes)
	$(COMPOSE) down

down-cloud: ## Stop OpenClaw + containerised Ollama
	$(COMPOSE) --profile ollama down

restart: ## Restart OpenClaw
	$(COMPOSE) restart openclaw

logs: ## Tail OpenClaw logs (Ctrl+C to stop)
	$(COMPOSE) logs -f openclaw

logs-openclaw: ## Tail OpenClaw logs only
	$(COMPOSE) logs -f openclaw

shell-openclaw: ## Open a shell inside the OpenClaw container
	$(COMPOSE) exec openclaw sh

pull-model: ## Pull a model via Docker Model Runner (usage: make pull-model MODEL=ai/qwen2.5:7B-Q4_K_M)
	docker model pull $(MODEL)

list-models: ## List models available in Docker Model Runner
	docker model list

status: ## Show container status and resource usage
	$(COMPOSE) ps
	@echo ""
	@docker stats --no-stream $$(docker compose ps -q) 2>/dev/null || true

clean: ## Remove containers AND volumes (destroys agent memory)
	@echo "WARNING: This will delete all agent memory and conversation history."
	@read -p "Are you sure? [y/N] " ans; [ "$$ans" = "y" ] || exit 1
	$(COMPOSE) --profile ollama down -v
