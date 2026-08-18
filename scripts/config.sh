# Settings. Override by exporting before running submit.sh.
IBEX_LOGIN=${IBEX_LOGIN:-glogin.ibex.kaust.edu.sa}
ROOT=${ROOT:-/ibex/user/$USER/ollama-jupyter}
IMAGE=${IMAGE:-docker://adilsalhi/ollama-jupyter:latest}
SIF=${SIF:-$ROOT/container/ollama-jupyter.sif}

JOB_TIME=${JOB_TIME:-04:00:00}
JOB_GPU=${JOB_GPU:-a100:1}
JOB_CPUS=${JOB_CPUS:-6}
JOB_MEM=${JOB_MEM:-64G}

# Chat model must be tool-capable and non-reasoning; completion model must
# support FIM. See README before changing these.
CHAT_MODEL=${CHAT_MODEL-mistral-small3.2:latest}
COMPLETION_MODEL=${COMPLETION_MODEL-qwen2.5-coder:1.5b}
EMBEDDING_MODEL=${EMBEDDING_MODEL-nomic-embed-text}

MODELS=$(printf '%s\n' "$CHAT_MODEL" "$COMPLETION_MODEL" "$EMBEDDING_MODEL" | sed '/^$/d' | sort -u)
