#!/bin/bash
# Qwen with a 64k context (scratch/agent/serve_qwen_64k.slurm, tunnel on localhost:8201). Patches only, no evaluation:
# on Matteo's Mac Docker cannot rebuild images while the VPN is on, and the harness deletes them first.
#   ./run_qwen_64k.sh test     2 tasks that failed with 32k         -> runs/qwen_nca_64k_test
#   ./run_qwen_64k.sh full     all our tasks; run it again to resume -> runs/qwen_nca_64k
# DRY_RUN=1 prints the commands only. MIN_CONTEXT=49152 accepts a smaller server (use the same one for Verified).
set -euo pipefail
[[ "${1:-}" == "test" || "${1:-}" == "full" ]] || { sed -n '2,6p' "$0"; exit 1; }
cd "$(dirname "$0")"
export NCA_ROOT="${NCA_ROOT:-$(cd ../.. && pwd)}"
export API_BASE="${API_BASE:-http://localhost:8201/v1}" EVAL=0
T="$PWD/validation/nca-tasks"
export SUBSET="$T/dataset" SPLIT=test TASK_REPO="$T"

if [[ "${DRY_RUN:-0}" != "1" ]]; then
  LEN=$(curl -fs -m 10 "$API_BASE/models" | python3 -c 'import json,sys; print(json.load(sys.stdin)["data"][0]["max_model_len"])' 2>/dev/null) \
    || { echo "ERROR: $API_BASE does not answer: is the job running and the tunnel open on port 8201?" >&2; exit 1; }
  (( LEN >= ${MIN_CONTEXT:-65536} )) || { echo "ERROR: this server has a context of $LEN tokens, expected ${MIN_CONTEXT:-65536}" >&2; exit 1; }
fi

case "${1:-}" in
  test) export OUT=qwen_nca_64k_test FILTER='^PrefectHQ__fastmcp-(6077|6245)$' ;;
  full) export OUT=qwen_nca_64k
        # tasks whose image is not on this Mac are left out (they would be saved as empty patches); add them later by running again
        FILTER=$(python3 - "$T/dataset/test.jsonl" <<'PY'
import json, re, subprocess, sys
have = set(subprocess.run(["docker", "images", "--format", "{{.Repository}}:{{.Tag}}"], capture_output=True, text=True, check=True).stdout.split())
tasks = [json.loads(l) for l in open(sys.argv[1])]
missing = [t["instance_id"] for t in tasks if t["image_name"] not in have]
print(f"{len(tasks) - len(missing)} tasks, image missing for: {missing or 'none'}", file=sys.stderr)
print("^(" + "|".join(re.escape(t["instance_id"]) for t in tasks if t["instance_id"] not in missing) + ")$")
PY
)
        export FILTER
        [[ "${DRY_RUN:-0}" == "1" ]] || python3 clean_preds.py "runs/$OUT" --apply ;;
esac
exec ./run_qwen.sh
