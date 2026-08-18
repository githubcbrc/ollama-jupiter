#!/bin/bash
# Runs inside the SIF. Ports and token come from job.slurm via --env.
set -euo pipefail

# Loopback only: Ollama has no auth, and its only client is JupyterLab on this
# same node. The base image ships OLLAMA_HOST=0.0.0.0, so this matters.
export OLLAMA_HOST=127.0.0.1:$OLLAMA_PORT
export OLLAMA_API_BASE=http://$OLLAMA_HOST
export OLLAMA_MODELS=$ROOT/models

ollama serve >"$RUN_DIR/ollama.log" 2>&1 &
ollama_pid=$!
trap 'kill $ollama_pid 2>/dev/null || true' EXIT
for _ in $(seq 60); do curl -sf "$OLLAMA_API_BASE/api/version" >/dev/null && break; sleep 2; done
curl -sf "$OLLAMA_API_BASE/api/version" >/dev/null || { tail -20 "$RUN_DIR/ollama.log"; exit 1; }

python3 "$ROOT/scripts/write-ai-config.py"

# %%ai validates ids against a static list that excludes local Ollama tags, so
# an alias is the only way in; it carries api_base too.
mkdir -p "$IPYTHONDIR/profile_default/startup"
cat > "$IPYTHONDIR/profile_default/startup/00-ai.py" <<PY
get_ipython().run_line_magic("load_ext", "jupyter_ai_magic_commands")
get_ipython().run_line_magic("ai", "alias coder ollama_chat/$CHAT_MODEL --api-base $OLLAMA_API_BASE")
PY

# The job prints the URL before JupyterLab is listening, so mark readiness here
# and let submit.sh wait on it — otherwise the printed URL 404s for ~a minute.
( for _ in $(seq 150); do
      curl -sf -o /dev/null "http://$NODE_FQDN:$JUPYTER_PORT/lab?token=$JUPYTER_TOKEN" &&
          touch "$RUN_DIR/ready" && break
      sleep 2
  done ) &

# Bound to the node FQDN so the login node can forward to it.
exec jupyter lab --no-browser --ip="$NODE_FQDN" --port="$JUPYTER_PORT" \
    --port-retries=0 --IdentityProvider.token="$JUPYTER_TOKEN" --ServerApp.root_dir="$ROOT/work"
