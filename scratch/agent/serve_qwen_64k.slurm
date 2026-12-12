#!/bin/bash
# Serve Qwen3.8-27B with vLLM from your OWN account, with a 64k context window (serve_qwen.slurm uses 32k).
# Why: with 32k, 6 of the first 12 tasks of our benchmark (all fastmcp) stopped with ContextWindowExceededError and an empty patch.
# Port 8201, so it can run next to serve_qwen.slurm (port 8200).
#   sbatch serve_qwen_64k.slurm                      (logs: qwen64-<jobid>.out / .err in the folder you submit from)
#   squeue --me -o "%j %T %N %L"                     (node name and time left)
#   on the Mac: ssh -N -L 8201:<node>:8201 <user>@usi.ch@bre.usi.ch
#SBATCH --job-name=qwen-64k
#SBATCH --nodes=1
#SBATCH --ntasks=1
#SBATCH --gres=gpu:1
#SBATCH --cpus-per-task=2
#SBATCH --partition=gpu
#SBATCH --mem=12G
#SBATCH --time=3:50:00
#SBATCH --output=qwen64-%j.out
#SBATCH --error=qwen64-%j.err

module load uv/0.12.7
module load cuda/13.2
export NCA="${NCA_DIR:-/scratch/nca-course/$USER}"
mkdir -p "$NCA" && [ -w "$NCA" ] || { echo "ERROR: cannot write to $NCA (submit with --export=ALL,NCA_DIR=<your folder>)" >&2; exit 1; }
export UV_CACHE_DIR="$NCA/.uv-cache" UV_PYTHON_INSTALL_DIR="$NCA/.uv-python" HF_HOME="$NCA/.cache/huggingface"

if [ ! -f "$NCA/.venv/bin/activate" ]; then (cd "$NCA" && uv venv --python 3.12 .venv) || exit 1; fi
source "$NCA/.venv/bin/activate"
python -c "import vllm" 2>/dev/null || uv pip install vllm==0.32.0 || exit 1

HF_MODEL_NAME="Qwen/Qwen3.8-27B"                       # same model, vLLM version and flags as serve_qwen.slurm
MODEL_CACHE="/models/hub/models--Qwen--Qwen3.8-27B"
LOCAL_MODEL_PATH="$MODEL_CACHE/snapshots/$(cat "$MODEL_CACHE/refs/main")"
PORT="${PORT:-8201}"
MAX_MODEL_LEN="${MAX_MODEL_LEN:-65536}"

echo "NODE=$(hostname)  PORT=$PORT  MAX_MODEL_LEN=$MAX_MODEL_LEN  started $(date)"
nvidia-smi --query-gpu=name,memory.total --format=csv,noheader
vllm serve "$LOCAL_MODEL_PATH" \
    --served-model-name "$HF_MODEL_NAME" \
    --host 0.0.0.0 --port "$PORT" \
    --max-model-len "$MAX_MODEL_LEN" \
    --max-num-seqs 16 \
    --reasoning-parser qwen3 \
    --enable-auto-tool-choice \
    --tool-call-parser qwen3_coder
