# ─────────────────────────────────────────────────────────────────────────────
# Ollama – self-hosted LLM inference server
#
# This Dockerfile extends the official ollama image and pre-pulls a model
# during the build so the container starts ready to serve immediately.
#
# Model selection:
#   qwen2.5:7b is a strong default for agentic tasks – it has native tool/
#   function-call support and fits in ~5 GB of VRAM (or runs on CPU).
#   Override with BUILD_ARG: --build-arg MODEL=llama4:scout
#
# Cloud portability:
#   - For GPU instances (AWS g4dn, DO GPU Droplets): add the NVIDIA deploy
#     block in docker-compose.yml (already commented in there)
#   - Ollama's API is OpenAI-compatible on /v1 – no code changes needed
# ─────────────────────────────────────────────────────────────────────────────

FROM ollama/ollama:latest

LABEL org.opencontainers.image.title="Ollama – self-hosted LLM"
LABEL org.opencontainers.image.description="OpenAI-compatible LLM server with pre-pulled model"

ARG MODEL=qwen2.5:7b

# curl is required by:
#   - the entrypoint.sh readiness poll  (curl http://localhost:11434/api/tags)
#   - the compose healthcheck           (same endpoint)
# The official ollama/ollama image is minimal and does not include curl.
RUN apt-get update && apt-get install -y --no-install-recommends curl \
    && rm -rf /var/lib/apt/lists/*

# Copy a startup script that handles first-run model pull gracefully.
# The pull is skipped if the model is already present in the mounted volume.
COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

EXPOSE 11434

ENTRYPOINT ["/entrypoint.sh"]
