#!/bin/bash
# Serve Qwen3.8-27B with vLLM on a GPU node for the whole job; the agent and the Docker
# sandboxes run on our Macs and reach the model through an SSH tunnel.
#   sbatch /scratch/nca-course/toscas/agent/serve_qwen.slurm
#   grep NODE= /scratch/nca-course/toscas/logs/qwen-serve-<jobid>.out      -> compute node name
#   (on the Mac, VPN on)  ssh -N -L 8200:<node>:8200 <user>@usi.ch@bre.usi.ch
#   curl -s localhost:8200/v1/models                                       -> must list Qwen/Qwen3.8-27B
#SBATCH --job-name=qwen-serve
#SBATCH --nodes=1
#SBATCH --ntasks=1
#SBATCH --gres=gpu:1
#SBATCH --cpus-per-task=2
#SBATCH --partition=gpu
#SBATCH --mem=12G
#SBATCH --time=3:50:00
#SBATCH --output=/scratch/nca-course/toscas/logs/qwen-serve-%j.out
#SBATCH --error=/scratch/nca-course/toscas/logs/qwen-serve-%j.err

source /scratch/nca-course/toscas/setup/env.sh
if [ ! -f "$NCA/.venv/bin/activate" ]; then (cd "$NCA" && uv venv --python 3.12 .venv); fi
source "$NCA/.venv/bin/activate"
python -c "import vllm" 2>/dev/null || uv pip install vllm==0.32.0

HF_MODEL_NAME="Qwen/Qwen3.8-27B"                       # same model and flags as the TA template
MODEL_CACHE="/models/hub/models--Qwen--Qwen3.8-27B"
LOCAL_MODEL_PATH="$MODEL_CACHE/snapshots/$(cat "$MODEL_CACHE/refs/main")"
PORT="${PORT:-8200}"
MAX_MODEL_LEN="${MAX_MODEL_LEN:-32768}"                 # try 65536 if trajectories hit the context limit

echo "NODE=$(hostname)  PORT=$PORT  started $(date)"
vllm serve "$LOCAL_MODEL_PATH" \
    --served-model-name "$HF_MODEL_NAME" \
    --host 0.0.0.0 --port "$PORT" \
    --max-model-len "$MAX_MODEL_LEN" \
    --max-num-seqs 16 \
    --reasoning-parser qwen3 \
    --enable-auto-tool-choice \
    --tool-call-parser qwen3_coder
