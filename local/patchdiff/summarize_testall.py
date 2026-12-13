#!/usr/bin/env python3
"""Summarize PatchDiff's "-o" run (all developer tests, = L1 on Verified) into a small CSV for the repo.

Reads <LOGGING>/<name>_testall.json (PatchDiff output) and the gold check that PatchDiff's old harness
wrote (<SWEBENCH_REPO>/gold.validate-gold.json), and writes <run>/l1_patchdiff.csv with one row per
plausible (L0-resolved) instance:
  instance_id, gold_ok_arm64, oracle_passed, oracle_failed, broken, l1_pass, status
  - broken  = tests that pass with the gold patch and fail with the agent's (oracle_pass_model_fail)
  - status  = pass | fail | inconclusive_env (gold patch itself fails in PatchDiff's arm64 image)
              | no_result (PatchDiff crashed or could not build the image)
Usage (from nca-project/local):
  python3 patchdiff/summarize_testall.py --name LunaLow --run runs/luna_verified
"""
import argparse, csv, glob, json, os, pathlib

T = os.path.expanduser(os.path.join(os.environ.get("NCA_ROOT", "~/3rd_Semester/NCA"), "tools"))
p = argparse.ArgumentParser()
p.add_argument("--name", required=True)
p.add_argument("--run", required=True)
p.add_argument("--logging", default=os.path.join(T, "patchdiff_work", "logs"))
p.add_argument("--gold", default=os.path.join(T, "SWE-bench-patchdiff", "gold.validate-gold.json"))
a = p.parse_args()

run = pathlib.Path(a.run)
res = json.loads(pathlib.Path(sorted(glob.glob(str(run / "results_*.json")), key=os.path.getmtime)[-1]).read_text())
plausible = sorted(res["resolved_ids"])
d = json.loads(pathlib.Path(a.logging, f"{a.name}_testall.json").read_text())
g = json.loads(pathlib.Path(a.gold).read_text()) if os.path.exists(a.gold) else {}
gold_ok = set(g.get("resolved_ids", []))
gold_seen = set(g.get("completed_ids", []))

rows = []
for iid in plausible:
    v = d.get(iid)
    gok = "yes" if iid in gold_ok else ("no" if iid in gold_seen else "unknown")
    if not isinstance(v, dict):
        rows.append([iid, gok, "", "", "", "", "no_result"]); continue
    broken = v.get("oracle_pass_model_fail", [])
    status = "inconclusive_env" if gok == "no" else ("pass" if not broken else "fail")
    rows.append([iid, gok, len(v.get("oracle_passed", [])), len(v.get("oracle_failed", [])),
                 len(broken), "" if status == "inconclusive_env" else str(not broken), status])

out = run / "l1_patchdiff.csv"
with open(out, "w", newline="") as f:
    w = csv.writer(f)
    w.writerow(["instance_id", "gold_ok_arm64", "oracle_passed", "oracle_failed", "broken", "l1_pass", "status"])
    w.writerows(rows)
for r in rows: print(*r, sep="\t")
print("->", out)
