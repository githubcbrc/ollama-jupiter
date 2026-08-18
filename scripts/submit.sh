#!/bin/bash -l
# Run this on an Ibex login node. Fetches the container, stages the models,
# submits the job, and prints the tunnel command and URL.
set -euo pipefail
cd "$(dirname "$0")"
source ./config.sh

# One session per user: a second job takes another GPU and both would write the
# same $ROOT/.jupyter and $ROOT/.ipython, crossing the wires between them.
existing=$(squeue -h -u "$USER" -n ollama-jupyter -t RUNNING,PENDING -o %i 2>/dev/null | head -1 || true)
if [[ -n ${existing:-} ]]; then
    echo "[submit] job $existing is already active — not starting a second one."
    block=$(sed -n '/^===/,/^===/p' "$ROOT/logs/ollama-jupyter-$existing.out" 2>/dev/null || true)
    if [[ -n $block ]]; then echo "$block"
    else echo "           still starting; details will appear in"
         echo "           $ROOT/logs/ollama-jupyter-$existing.out"; fi
    echo "Run 'scancel $existing' first if you want a fresh session."
    exit 0
fi

parent=$(dirname "$ROOT")
[[ -d $parent ]] || { echo "$parent does not exist — check your Ibex storage allocation" >&2; exit 1; }
mkdir -p "$ROOT"/{container,models,work,logs,runs,scripts}
cp job.slurm container-start.sh write-ai-config.py "$ROOT/scripts/"

module load singularity 2>/dev/null || true

[[ -f $SIF ]] || {
    echo "[prep] pulling $IMAGE"
    APPTAINER_CACHEDIR=$ROOT/.cache SINGULARITY_CACHEDIR=$ROOT/.cache \
        singularity pull "$SIF" "$IMAGE"
}

port=$(python3 -c 'import socket;s=socket.socket();s.bind(("",0));print(s.getsockname()[1])')
oll() { singularity exec -B /ibex --env OLLAMA_MODELS="$ROOT/models" \
        --env OLLAMA_HOST="127.0.0.1:$port" "$SIF" ollama "$@"; }

oll serve >"$ROOT/logs/stage.log" 2>&1 &
stage_pid=$!
trap 'kill $stage_pid 2>/dev/null || true' EXIT
for _ in $(seq 30); do curl -sf "http://127.0.0.1:$port/api/version" >/dev/null && break; sleep 1; done
curl -sf "http://127.0.0.1:$port/api/version" >/dev/null || {
    echo "ollama did not start; see $ROOT/logs/stage.log" >&2; tail -5 "$ROOT/logs/stage.log" >&2; exit 1; }

# ollama pull is idempotent, so this is also the "already staged" path.
while read -r m; do echo "[prep] $m"; oll pull "$m" </dev/null; done <<<"$MODELS"
kill $stage_pid 2>/dev/null || true; trap - EXIT

job=$(sbatch --parsable --chdir="$ROOT/logs" \
    --time="$JOB_TIME" --gpus-per-node="$JOB_GPU" \
    --cpus-per-gpu="$JOB_CPUS" --mem="$JOB_MEM" \
    --export=ALL,ROOT="$ROOT",SIF="$SIF",IBEX_LOGIN="$IBEX_LOGIN",CHAT_MODEL="$CHAT_MODEL",COMPLETION_MODEL="$COMPLETION_MODEL",EMBEDDING_MODEL="$EMBEDDING_MODEL" \
    "$ROOT/scripts/job.slurm")

out=$ROOT/logs/ollama-jupyter-$job.out
echo "[submit] job $job — waiting for JupyterLab to come up"
for _ in $(seq 180); do
    [[ -f $ROOT/runs/$job/ready ]] && break
    # squeue exits 0 with no rows for a job that has left the queue, so test the
    # output, not the exit status.
    state=$(squeue -h -j "$job" -o %T 2>/dev/null || true)
    [[ -n $state ]] || { echo "job $job is no longer queued — it ended. Log:" >&2
                         tail -30 "$out" >&2; exit 1; }
    sleep 5
done
if [[ ! -f $ROOT/runs/$job/ready ]]; then
    echo "[submit] still $(squeue -h -j "$job" -o %T 2>/dev/null) after 15 min."
    echo "[submit] Leave it; when it starts, get the tunnel command with:"
    echo "           cat $out"
    exit 0
fi
sed -n '/^===/,/^===/p' "$out"
echo "Stop with: scancel $job"
