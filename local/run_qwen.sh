#!/bin/bash
# Qwen3.8-27B (vLLM on the cluster, reached through the SSH tunnel on localhost:8200) via run_luna.sh.
# Replaces `env $QWEN ...` from the to-do: zsh (macOS default) does not word-split $QWEN.
# Usage (from local/, tunnel open):
#   FILTER='^django__django-13195$' OUT=qwen_single ./run_qwen.sh
#   FILTER="$(cat analysis/verified_filter_all.txt)" OUT=qwen_verified ./run_qwen.sh
#   SUBSET=$T/dataset SPLIT=test TASK_REPO=$T SLICE=0:$N OUT=qwen_nca ./run_qwen.sh
export MODEL="${MODEL:-hosted_vllm/Qwen/Qwen3.8-27B}"
export API_BASE="${API_BASE:-http://localhost:8200/v1}"
export TEMPERATURE="${TEMPERATURE:-1.0}"
export REASONING_EFFORT="${REASONING_EFFORT:-medium}"
export WORKERS="${WORKERS:-4}"
exec bash "$(dirname "$0")/run_luna.sh" "$@"
