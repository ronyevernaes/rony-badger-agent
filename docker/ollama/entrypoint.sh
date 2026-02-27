#!/bin/sh
# ─────────────────────────────────────────────────────────────────────────────
# Ollama entrypoint
#
# 1. Starts the ollama server in the background
# 2. Waits for it to be ready
# 3. Pulls the default model if not already present in the volume
# 4. Creates a custom model variant with the correct context window (16384)
#    so OpenClaw's ~10k system prompt fits without truncation
# 5. Foregrounds the server process
# ─────────────────────────────────────────────────────────────────────────────

set -e

MODEL="${OLLAMA_DEFAULT_MODEL:-qwen2.5:7b}"
CTX="${OLLAMA_NUM_CTX:-16384}"

echo "[ollama-entrypoint] Starting ollama server..."
ollama serve &
SERVER_PID=$!

# Wait until the API is accepting connections
echo "[ollama-entrypoint] Waiting for ollama to be ready..."
until curl -sf http://localhost:11434/api/tags > /dev/null 2>&1; do
  sleep 1
done

echo "[ollama-entrypoint] Server is ready."

# Pull the model only if it is not already present
if ollama list | grep -q "^${MODEL}"; then
  echo "[ollama-entrypoint] Model '${MODEL}' already present – skipping pull."
else
  echo "[ollama-entrypoint] Pulling model '${MODEL}'..."
  ollama pull "${MODEL}"
  echo "[ollama-entrypoint] Model '${MODEL}' pulled successfully."
fi

# Create a custom Modelfile to bake in the context window size.
# Ollama ignores OLLAMA_NUM_CTX as a global env var; the only reliable way
# to set a default num_ctx is via a Modelfile. We create a thin wrapper model
# called "<base>-ctx" (e.g. qwen2.5:7b-ctx) that inherits the base weights
# but overrides the context window.
CTX_MODEL="${MODEL}-ctx"
echo "[ollama-entrypoint] Creating context-aware model '${CTX_MODEL}' (num_ctx=${CTX})..."
MODELFILE="/tmp/${CTX_MODEL}.Modelfile"
echo "FROM ${MODEL}" > "${MODELFILE}"
echo "PARAMETER num_ctx ${CTX}" >> "${MODELFILE}"
ollama create "${CTX_MODEL}" -f "${MODELFILE}"
rm -f "${MODELFILE}"
echo "[ollama-entrypoint] Model '${CTX_MODEL}' ready."

# Re-attach to the server process so Docker tracks its lifecycle
wait $SERVER_PID
