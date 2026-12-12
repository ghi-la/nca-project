#!/bin/bash
# One-time PatchDiff setup on the Mac (P2). Safe to re-run.
#   bash local/patchdiff/setup_patchdiff.sh
# Then smoke test (RQ1 mode, runs developer tests only, costs $0):
#   cd $TOOLS/PatchDiff && source .venv/bin/activate && source ~/.nca_openai
#   python -m src.framework -o -t OpenHands -i django__django-11532 --remove_image
#
# Notes (read from PatchDiff's code, 12/12):
#  - PatchDiff calls `python -m swebench.harness.run_evaluation` (old 2.x CLI) with cwd=SWEBENCH_REPO
#    to build the image and get eval.sh. So it needs swebench==2.0.12 in ITS venv (from environment.yml)
#    and a separate SWE-bench v2.0.12 checkout as SWEBENCH_REPO. Do NOT point it at tools/SWE-bench (new CLI).
#  - It finds images by the regex `sweb.eval.<arch>.<instance_id>`, so our pulled
#    `swebench/sweb.eval.x86_64.<x>_1776_<y>` images are NOT reused. On an M-series Mac, swebench 2.0.12
#    builds native arm64 images itself (base + env + instance, ~3 GB, first one slow). Expected.
#  - LLM is hard-coded to gpt-4o-mini-2024-07-18 in src/llm.py (default arg of get_response_litellm).
#  - OPENAI_API_KEY is read from the environment (we patch config.py), never written to disk.
set -euo pipefail
NCA_ROOT="${NCA_ROOT:-$HOME/3rd_Semester/NCA}"
TOOLS="$NCA_ROOT/tools"
PD="$TOOLS/PatchDiff"
SWB_OLD="$TOOLS/SWE-bench-patchdiff"
WORK="$TOOLS/patchdiff_work"
mkdir -p "$TOOLS" "$WORK/logs" "$WORK/tmp" "$WORK/runall_cache"

[ -d "$PD/.git" ]      || git clone https://github.com/ZJU-CTAG/PatchDiff.git "$PD"
[ -d "$SWB_OLD/.git" ] || git clone --depth 1 --branch v2.0.12 https://github.com/SWE-bench/SWE-bench.git "$SWB_OLD"

cd "$PD"
[ -d .venv ] || uv venv --python 3.10 .venv
source .venv/bin/activate
# pip section of environment.yml (exact versions, incl. swebench==2.0.12)
sed -n '/^ *- pip:/,$p' environment.yml | sed -n 's/^ *- \([A-Za-z0-9_.-]*==[^ ]*\).*/\1/p' > requirements-mac.txt
uv pip install -r requirements-mac.txt

python3 - "$WORK" "$SWB_OLD" <<'PY'
import re, sys, pathlib
work, swb = sys.argv[1], sys.argv[2]
p = pathlib.Path("src/config.py"); s = p.read_text()
repl = {
    "LOGGING": f'"{work}/logs"',
    "TEMP_PATH": f'"{work}/tmp"',
    "RUNALL_CACHE_PATH": f'"{work}/runall_cache"',
    "SWEBENCH_REPO": f'"{swb}"',
    "OPENAI_API_KEY": 'os.environ.get("OPENAI_API_KEY", "")',
}
for k, v in repl.items():
    s = re.sub(rf'^{k}\s*=.*$', f'{k} = {v}', s, count=1, flags=re.M)
p.write_text(s)
print(s.split("# You do not")[0])
PY

python -c "import swebench, litellm, tree_sitter, unidiff; print('imports OK, swebench', swebench.__version__)"
docker info >/dev/null && echo "docker OK" || echo "WARNING: Docker Desktop is not running"
echo "PatchDiff ready in $PD"
