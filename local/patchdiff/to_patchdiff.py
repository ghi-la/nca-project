#!/usr/bin/env python3
"""Register one of our mini-swe-agent runs on SWE-bench Verified as a PatchDiff "tool".

PatchDiff reads, for each tool, <PatchDiff>/data/tool_results/<dir>/all_preds.jsonl
({"instance_id", "model_patch"} per line) and results.json ({"resolved": [...]}),
and only processes the resolved (plausible, L0-passing) instances. This script writes
both files from <run>/preds.json and the newest <run>/results_*.json, and adds the tool
to TOOL_RESULTS in PatchDiff's src/config.py (idempotent).

Usage (from nca-project/local):
  python3 patchdiff/to_patchdiff.py --run runs/luna_verified        --name LunaLow
  python3 patchdiff/to_patchdiff.py --run runs/luna_verified_medium --name LunaMedium
  python3 patchdiff/to_patchdiff.py --run runs/qwen_verified_64k    --name Qwen
Then, in PatchDiff (venv active, OPENAI_API_KEY set):
  python -m src.framework -o -t LunaLow --remove_image          # L1: all developer tests (free)
  python -m src.framework    -t LunaLow -n 10 -r 2 --remove_image  # L2: differentiating tests (paid)
  python -m src.framework --filter_flaky -t LunaLow --remove_image
Outputs: <LOGGING>/<name>_testall.json and <LOGGING>/<name>.json (LOGGING is set in config.py).
"""
import argparse, glob, json, os, pathlib, re, sys

p = argparse.ArgumentParser()
p.add_argument("--run", required=True, help="run folder with preds.json and results_*.json")
p.add_argument("--name", required=True, help="tool name for -t (letters/digits only)")
p.add_argument("--patchdiff", default=os.path.expanduser(
    os.path.join(os.environ.get("NCA_ROOT", "~/3rd_Semester/NCA"), "tools", "PatchDiff")))
a = p.parse_args()

if not re.fullmatch(r"[A-Za-z][A-Za-z0-9_]*", a.name):
    sys.exit("--name: letters, digits and _ only")
run = pathlib.Path(a.run)
pd = pathlib.Path(os.path.expanduser(a.patchdiff))
cfg = pd / "src" / "config.py"
if not cfg.is_file():
    sys.exit(f"PatchDiff config not found: {cfg}")

preds = json.loads((run / "preds.json").read_text())
res_files = sorted(glob.glob(str(run / "results_*.json")), key=os.path.getmtime)
if not res_files:
    sys.exit(f"no results_*.json in {run}: evaluate the run first")
res = json.loads(pathlib.Path(res_files[-1]).read_text())
resolved = sorted(res.get("resolved_ids", res.get("resolved", [])))

rows = [{"instance_id": iid, "model_patch": v.get("model_patch") or ""}
        for iid, v in sorted(preds.items())]
missing = [i for i in resolved if i not in preds]
if missing:
    sys.exit(f"resolved ids missing from preds.json: {missing}")

out = pd / "data" / "tool_results" / f"nca_{a.name}"
out.mkdir(parents=True, exist_ok=True)
with open(out / "all_preds.jsonl", "w") as f:
    for r in rows:
        f.write(json.dumps(r) + "\n")
(out / "results.json").write_text(json.dumps({"resolved": resolved}, indent=1) + "\n")

line = f'TOOL_RESULTS["{a.name}"] = os.path.join(_TOOL_RESULTS, "nca_{a.name}")  # added by to_patchdiff.py\n'
s = cfg.read_text()
if line not in s:
    marker = "# temp path for generated files"
    s = s.replace(marker, line + "\n" + marker, 1) if marker in s else s + "\n" + line
    cfg.write_text(s)

print(f"{a.name}: {len(rows)} patches, {len(resolved)} resolved (from {os.path.basename(res_files[-1])})")
print(f"  -> {out}")
print(f"  resolved: {' '.join(resolved)}")
