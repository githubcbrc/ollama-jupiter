#!/bin/bash -l
#SBATCH --job-name=ollama-jupyter
#SBATCH --nodes=1
#SBATCH --partition=batch
#SBATCH --output=ollama-jupyter-%j.out
#SBATCH --error=ollama-jupyter-%j.out
set -euo pipefail

module purge 2>/dev/null || true
module load singularity

run=$ROOT/runs/$SLURM_JOB_ID
mkdir -p "$run" "$ROOT/work"

# Kept off the home quota, per KAUST guidance.
export JUPYTER_CONFIG_DIR=$ROOT/.jupyter
export JUPYTER_DATA_DIR=$ROOT/.local/share/jupyter
export JUPYTER_RUNTIME_DIR=$JUPYTER_DATA_DIR/runtime
export IPYTHONDIR=$ROOT/.ipython
export XDG_RUNTIME_DIR=/tmp
mkdir -p "$JUPYTER_CONFIG_DIR" "$JUPYTER_RUNTIME_DIR" "$IPYTHONDIR"

free_port() { python3 -c 'import socket;s=socket.socket();s.bind(("",0));print(s.getsockname()[1])'; }
node=$(hostname -s).ibex.kaust.edu.sa
jport=$(free_port)
oport=$(free_port)
token=$(python3 -c 'import secrets;print(secrets.token_hex(24))')

cat <<INFO
================================================================================
 On your laptop, in a new terminal (no shell appears — that is correct;
 it is a tunnel. Leave it open, Ctrl-C to close):

   ssh -N -L $jport:$node:$jport $USER@$IBEX_LOGIN

 Then open:

   http://localhost:$jport/lab?token=$token

 Chat with Jupyternaut in the sidebar, or use %%ai coder in a cell.
================================================================================
INFO

exec singularity exec --nv -B /ibex \
    --env OLLAMA_PORT="$oport" --env JUPYTER_PORT="$jport" \
    --env JUPYTER_TOKEN="$token" --env NODE_FQDN="$node" \
    --env ROOT="$ROOT" --env RUN_DIR="$run" \
    --env JUPYTER_CONFIG_DIR="$JUPYTER_CONFIG_DIR" --env IPYTHONDIR="$IPYTHONDIR" \
    --env CHAT_MODEL="$CHAT_MODEL" --env COMPLETION_MODEL="$COMPLETION_MODEL" \
    --env EMBEDDING_MODEL="$EMBEDDING_MODEL" \
    "$SIF" bash "$ROOT/scripts/container-start.sh"
