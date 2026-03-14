# ─────────────────────────────────────────────────────────────────────────────
# OpenClaw – AI agent gateway
#
# Build stages:
#   deps   – builds all native addons (node-llama-cpp, koffi) on Debian
#   runner – lean Debian slim runtime image (no build tools)
#
# Why Debian (bookworm) instead of Alpine:
#   openclaw bundles node-llama-cpp which compiles llama.cpp from source.
#   llama.cpp requires glibc + linux kernel headers; Alpine's musl libc and
#   absent kernel headers cause compilation failures.
#
# Cloud portability notes:
#   - Build and push with:  docker buildx build --platform linux/amd64,linux/arm64
#   - AWS ECS:  push to ECR, reference in task definition
#   - Digital Ocean App Platform: push to DOCR or use Dockerfile deploy
# ─────────────────────────────────────────────────────────────────────────────

# ── Stage 1: build (Debian – full glibc + kernel headers) ────────────────────
FROM node:22-bookworm AS deps

# openclaw version to install. Defaults to "latest".
# Override at build time to pin a specific release:
#   docker compose build --build-arg OPENCLAW_VERSION=2026.2.25
# or via OPENCLAW_VERSION in .env (picked up by docker-compose.yml).
ARG OPENCLAW_VERSION=latest

WORKDIR /app

# Full native build toolchain:
#   git          – npm resolves git-sourced deps
#   cmake        – koffi (cnoke) and node-llama-cpp build system
#   g++ / make   – C++ compilation
#   python3      – node-gyp helper scripts
#   linux-headers-amd64 / linux-libc-dev – linux/limits.h and friends
#                  (node-llama-cpp's arg.cpp includes <linux/limits.h>)
RUN apt-get update && apt-get install -y --no-install-recommends \
        git \
        cmake \
        g++ \
        make \
        python3 \
        linux-libc-dev \
    && rm -rf /var/lib/apt/lists/*

# Install openclaw globally so the binary is in PATH.
# node-llama-cpp will compile llama.cpp here (takes ~3 min; result is cached).
RUN npm install -g openclaw@${OPENCLAW_VERSION} \
    && npm cache clean --force

# ── Stage 2: runtime (Debian slim – no build tools) ──────────────────────────
FROM node:22-bookworm-slim AS runner

# Runtime metadata
LABEL org.opencontainers.image.title="OpenClaw Agent Gateway"
LABEL org.opencontainers.image.description="Self-hosted AI agent gateway backed by a local LLM"
LABEL org.opencontainers.image.source="https://github.com/ronyevernaes/openclaw-at-home"

# curl    – healthcheck + HTTP downloads
# tini    – proper PID 1: forwards signals and reaps zombie processes
# wget    – alternative downloader used by some skills
# git     – workspace git ops
# jq      – JSON processing in shell scripts / skills
# python3 / python3-pip – scripting, skill helpers
# ripgrep – fast text search (rg)
# fd-find – fast file finder (fdfind)
# ffmpeg  – media processing skills
# sqlite3 – lightweight DB access in skills
RUN apt-get update && apt-get install -y --no-install-recommends \
        curl \
        tini \
        wget \
        git \
        jq \
        python3 \
        python3-pip \
        ripgrep \
        fd-find \
        ffmpeg \
        sqlite3 \
    && rm -rf /var/lib/apt/lists/*

# Copy the globally installed openclaw package (all node_modules + compiled natives)
COPY --from=deps /usr/local/lib/node_modules /usr/local/lib/node_modules

# npm creates /usr/local/bin/openclaw as a symlink:
#   /usr/local/bin/openclaw -> ../lib/node_modules/openclaw/openclaw.mjs
# COPY --from dereferences symlinks (copies the file contents instead), so the
# relative ./dist/entry.js import inside openclaw.mjs resolves against /usr/local/bin/
# instead of the package root – causing "missing dist/entry.js".
# Recreate the symlink explicitly so imports resolve correctly.
RUN ln -sf ../lib/node_modules/openclaw/openclaw.mjs /usr/local/bin/openclaw \
    && chmod +x /usr/local/lib/node_modules/openclaw/openclaw.mjs

# Config and data directory – will be mounted as a volume in compose
RUN mkdir -p /root/.openclaw /workspace

WORKDIR /workspace

# OpenClaw gateway default port
EXPOSE 18789

# Use tini as the init process to handle SIGTERM/SIGINT correctly
ENTRYPOINT ["/usr/bin/tini", "--"]

# Run the gateway in foreground mode (correct for containers – no systemd/launchd).
# --bind lan  → listen on 0.0.0.0 so Docker's port mapping can reach the process.
# OPENCLAW_GATEWAY_TOKEN is read from the environment automatically.
CMD ["openclaw", "gateway", "run", "--bind", "lan"]
