# openclaw-at-home

A self-hosted AI agent stack – OpenClaw backed by a fully local LLM via **Docker Model Runner**.

## Architecture

```
┌──────────────────────────────────────────────────────────────┐
│                     Docker Compose stack                     │
│                                                              │
│  ┌──────────────┐       ┌──────────────────────────────────┐ │
│  │  openclaw    │──────▶│       Docker Model Runner        │ │
│  │  (agent GW)  │  /api │  (LLM inference, Metal / GPU)    │ │
│  │  :18789      │       │  model-runner.docker.internal    │ │
│  └──────────────┘       └──────────────────────────────────┘ │
│         │                                                    │
│   volume: openclaw_data                                      │
└──────────────────────────────────────────────────────────────┘
```

- **OpenClaw** – Node.js agent gateway; agentic loop, memory, skills, web UI
- **Docker Model Runner** – built-in Docker Desktop inference engine; runs models locally via Metal (macOS) or NVIDIA GPU (Linux)

No cloud API keys required. Everything runs on your machine.

## Prerequisites

- **Docker Desktop 4.40+** with Docker Model Runner enabled (macOS / Windows)
  - Docker Engine + Compose v2 also works on Linux (see [Cloud / Ollama mode](#cloud--ollama-mode))
- **~2.4 GB** free disk space for the default model (`ai/qwen3:4B-UD-Q4_K_XL`)
- **12 GB RAM** recommended for Docker Desktop (set in Docker Desktop → Settings → Resources)

## Quick start

```bash
# 1. Clone and enter the repo
git clone https://github.com/ronyevernaes/openclaw-at-home
cd openclaw-at-home

# 2. Create your .env and pull the default model
make setup

# 3. Build the OpenClaw image and start
make up
```

OpenClaw web UI is available at **http://localhost:18789**

The first startup takes ~3 minutes while Docker builds the OpenClaw image (compiles native addons). Subsequent starts are instant.

## Control UI access & device pairing

> **⚠️ Warning – `dangerouslyDisableDeviceAuth`**
>
> By default this setup sets `gateway.controlUi.dangerouslyDisableDeviceAuth: true` in
> `config/openclaw.json`. This **disables** OpenClaw's cryptographic device-pairing
> handshake for the Control UI, meaning any browser that presents a valid gateway token
> can connect without going through a per-device approval step.
>
> This is intentional for a **local single-user container** where the token alone is
> sufficient protection. However, be aware of the tradeoffs:
>
> | Setting | Behaviour | Suitable for |
> |---|---|---|
> | `dangerouslyDisableDeviceAuth: true` | Token = full access, no per-device approval | Local dev, single user |
> | `dangerouslyDisableDeviceAuth: false` | Each browser must be explicitly approved | Multi-user, exposed deployments |
>
> **If you expose the gateway to a network** (e.g. cloud deployment, LAN), set this to
> `false` and change `OPENCLAW_TOKEN` in `.env` to a strong random secret. After doing
> so, the first browser to connect will be held at a "pairing required" screen until you
> approve it from the CLI inside the container:
>
> ```bash
> # List pending approval requests
> docker exec openclaw-at-home cat /root/.openclaw/devices/pending.json
>
> # Approve by request ID (shown in pending.json)
> docker exec openclaw-at-home node -e "
>   const fs = require('fs');
>   const code = '<REQUEST_ID>';
>   const pf = '/root/.openclaw/devices/pending.json';
>   const af = '/root/.openclaw/devices/paired.json';
>   const p = JSON.parse(fs.readFileSync(pf,'utf8'));
>   const a = JSON.parse(fs.readFileSync(af,'utf8'));
>   a[code] = p[code]; delete p[code];
>   fs.writeFileSync(af, JSON.stringify(a,null,2));
>   fs.writeFileSync(pf, JSON.stringify(p,null,2));
>   console.log('Approved:', code);
> "
> docker compose restart openclaw
> ```
>
> Note: pairing is **cryptographic** — the browser stores a keypair in localStorage.
> If you clear browser storage or switch browsers, a new pairing request will be generated
> and must be approved again.

## Switching models

`.env` is the single source of truth — `config/openclaw.json` reads `OLLAMA_DEFAULT_MODEL` automatically.

1. Pull the new model via Docker Model Runner:
   ```bash
   docker model pull ai/qwen3:8B-Q4_K_M
   ```

2. Update `OLLAMA_DEFAULT_MODEL` in `.env`:
   ```
   OLLAMA_DEFAULT_MODEL=ai/qwen3:8B-Q4_K_M
   ```

3. Restart OpenClaw:
   ```bash
   make restart
   ```

### Recommended models

Benchmarked on Apple Silicon via [Docker's tool-calling evaluation](https://www.docker.com/blog/local-llm-tool-calling-a-practical-evaluation/):

| Model | VRAM | Tool-call F1 | Notes |
|---|---|---|---|
| `ai/qwen3:4B-UD-Q4_K_XL` | 3.8 GiB | — | **Default.** Best speed/quality on ≤12 GB |
| `ai/qwen3:8B-Q4_K_M` | 5.8 GiB | 0.919 | Best local tool use, needs ≥12 GB |
| `ai/qwen3:14B-Q6_K` | 12.3 GiB | 0.943 | Highest quality, needs ≥16 GB |
| `ai/qwen2.5:7B-Q4_K_M` | 4.8 GiB | 0.753 | Lighter alternative |

> **Tip:** Set Docker Desktop memory to at least 12 GB (Settings → Resources → Memory) for smooth 8B inference.

## Pinning the OpenClaw version

By default the image always installs the latest OpenClaw release. To pin a specific version, set `OPENCLAW_VERSION` in `.env` and rebuild:

```bash
# .env
OPENCLAW_VERSION=2026.2.25
```
```bash
make up-fresh   # rebuilds without cache, installs the pinned version
```

Leave `OPENCLAW_VERSION=latest` to always get the newest release. Find available versions at [npmjs.com/package/openclaw](https://www.npmjs.com/package/openclaw).

## Useful commands

```bash
make logs          # tail OpenClaw logs
make status        # container status + resource usage
make list-models   # list models available in Docker Model Runner
make pull-model MODEL=ai/qwen3:8B-Q4_K_M  # pull a specific model
make restart       # restart OpenClaw (picks up .env changes)
make up-fresh      # rebuild image without cache (picks up new OPENCLAW_VERSION)
make down          # stop everything (keeps volumes)
make clean         # stop + delete volumes (destroys agent memory!)
```

## Cloud / Ollama mode

For Linux hosts or cloud VMs without Docker Model Runner, a containerised **Ollama** service is included:

```bash
make up-cloud
```

This starts Ollama alongside OpenClaw and uses GPU if the NVIDIA Container Toolkit is installed. Uncomment the `deploy.resources` block in `docker-compose.yml` to enable GPU passthrough.

Set `OLLAMA_BASE_URL=http://ollama:11434` in `.env` when using this mode.

**Cloud deployment (Digital Ocean / AWS ECS)**
```bash
# On the host
git clone https://github.com/ronyevernaes/openclaw-at-home
cd openclaw-at-home
make setup && make up-cloud
```

For AWS ECS: push the OpenClaw image to ECR and use an EFS mount for `openclaw_data` so agent memory persists across task restarts.

## Project structure

```
.
├── docker-compose.yml          # Compose stack definition
├── docker/
│   ├── openclaw/
│   │   └── Dockerfile          # OpenClaw agent gateway image (multi-stage)
│   └── ollama/
│       ├── Dockerfile          # Ollama inference server image (cloud/Linux mode)
│       └── entrypoint.sh       # Auto-pulls model on first start
├── config/
│   └── openclaw.json           # OpenClaw config (mounted read-only)
├── workspace/                  # Persistent agent workspace (read/write)
├── .env.example                # Environment variable template
└── Makefile                    # Convenience commands
```
