#!/usr/bin/env python3
"""L1 validation on our benchmark: run the FULL developer test suite on agent patches.

For every task:
  reference = gold patch + test patch, full suite, --ref-runs times (cached per task)
  candidate = agent patch (preds.json) + test patch, full suite once
  L1 breaks = tests that pass in EVERY reference run and do not pass with the agent patch
Tests that fail or are flaky in the reference are ignored (same idea as PatchDiff's RQ1).
Names with line numbers (`file.md:56-58`): when a patch moves the lines of that file the same test gets another
name, so such tests are matched one to one without the numbers. Rule agreed on 13 December 2026, after seeing
python-sdk-3719, and applied to every run.
L1 pass = L0 resolved and no break.

Run in the SWE-bench venv with Docker running. Task images are the ones built by
validate_tasks.py (rebuilt from the task folder if missing).
    python l1_full_suite.py --run ../runs/luna_nca                  # L0-resolved patches only (default)
    python l1_full_suite.py --run ../runs/luna_nca --all            # every non-empty patch
    python l1_full_suite.py --run ../runs/luna_nca --ids scrapy__scrapy-8193
    python l1_full_suite.py --ref-only --ids psf__black-5259        # only build the reference (free, slow)
    python l1_full_suite.py --run ../runs/luna_nca --from-logs      # only compare again, from <run>/l1/logs (no Docker)
Writes: <run>/l1/<id>.json, <run>/l1_summary.csv;  reference cache: <tasks>/_l1_ref/<id>.json
"""
from __future__ import annotations

import argparse
import concurrent.futures as cf
import csv
import json
import re
import subprocess
import sys
from pathlib import Path

import yaml

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "validation"))
import validate_tasks as vt  # noqa: E402  (same docker runner, parser and markers)


def suite_script(meta: dict, spec: dict, suite: dict, patch: str, test_patch: str, xdist: int) -> str:
    _, existing, _ = vt.analyse_test_patch(test_patch)
    base = meta["base_commit"]
    reset = f"git checkout {base} -- {' '.join(existing)}" if existing else ":"
    ignores = " ".join(f"--ignore={p}" for p in [*spec.get("exclude_tests", []), *suite.get("ignore", [])])
    xd = (f'XD=""; python -c "import xdist" 2>/dev/null && XD="-n {xdist}"' if xdist else 'XD=""')
    return f"""cat > /tmp/cand.patch <<'EOF_NCA_CAND_PATCH_4d2b'
{vt.ensure_nl(patch)}EOF_NCA_CAND_PATCH_4d2b
cd /testbed
git apply -v /tmp/cand.patch || patch --batch --fuzz=5 -p1 -i /tmp/cand.patch || {{ echo 'NCA_GOLD_PATCH_FAILED'; exit 97; }}
{reset}
git apply -v - <<'EOF_NCA_TEST_PATCH_7f3a'
{vt.ensure_nl(test_patch)}EOF_NCA_TEST_PATCH_7f3a
{xd}
set -x  # the trace prints the two markers below, which the parser looks for
: '{vt.START}'
{spec['test_cmd']} $XD {ignores} {' '.join(suite.get('paths', ['tests']))}
: '{vt.END}'
"""


def ensure_image(task_dir: Path, image: str, logdir: Path) -> bool:
    if subprocess.run(["docker", "image", "inspect", image], capture_output=True).returncode == 0:
        return True
    vt.say(f"[{task_dir.name}] image missing, building {image}")
    return vt.build(task_dir, image, logdir, 3600)


def reference(task_dir: Path, meta, spec, suite, a) -> dict | None:
    cache = Path(a.tasks) / "_l1_ref" / f"{task_dir.name}.json"
    if cache.exists() and not a.force_ref:
        return json.loads(cache.read_text())
    logdir = Path(a.tasks) / "_l1_ref" / "logs" / task_dir.name
    logdir.mkdir(parents=True, exist_ok=True)
    if not ensure_image(task_dir, meta["image"], logdir):
        return None
    script = suite_script(meta, spec, suite, (task_dir / "gold.patch").read_text(),
                          (task_dir / "test.patch").read_text(), a.xdist)
    runs = []
    for r in range(1, a.ref_runs + 1):
        vt.say(f"[{task_dir.name}] reference run {r}/{a.ref_runs}")
        res, _ = vt.run_tests(meta["image"], script, logdir / f"gold_{r}.log", a.timeout, False)
        if not res:
            vt.say(f"[{task_dir.name}] reference run failed, see {logdir}")
            return None
        runs.append(res)
    names = sorted(set().union(*runs))
    ok = {t: [r.get(t) in vt.PASS for r in runs] for t in names}
    ref = {"runs": a.ref_runs,
           "passing": [t for t in names if all(ok[t])],
           "flaky": [t for t in names if any(ok[t]) and not all(ok[t])],
           "failing": [t for t in names if not any(ok[t])]}
    cache.write_text(json.dumps(ref, indent=1))
    return ref


LINES = re.compile(r":(\d+)(?:-\d+)?(?=\]?$)")  # a line number, or a range, at the end of a test name


def match_renamed(ref: dict, res: dict) -> dict[str, str]:
    """{reference test: candidate test} for passing reference tests whose name only differs in the line numbers.

    One to one: an exact name always wins, and a candidate test is used once. If there are more candidates than
    reference tests, the ones that do not pass are taken first, so that a failure is never hidden."""
    known = {*ref["passing"], *ref["flaky"], *ref["failing"]}
    line = lambda t: int(LINES.search(t).group(1))  # noqa: E731
    free: dict[str, list[str]] = {}
    for t in res:
        if t not in known and LINES.search(t):
            free.setdefault(LINES.sub("", t), []).append(t)
    lost: dict[str, list[str]] = {}
    for t in ref["passing"]:
        if t not in res and LINES.search(t):
            lost.setdefault(LINES.sub("", t), []).append(t)
    out = {}
    for name, tests in lost.items():
        cands = sorted(free.get(name, []), key=lambda t: (res[t] in vt.PASS, line(t)))[: len(tests)]
        out.update(zip(sorted(tests, key=line), sorted(cands, key=line)))
    return out


def check(iid: str, patch: str | None, l0: bool | None, ctx: dict, a) -> dict:
    task_dir = Path(a.tasks) / "tasks" / iid
    row = {"instance_id": iid, "l0_resolved": l0, "ref_passing": "", "ref_flaky": "", "broken": "",
           "l1_pass": "", "status": ""}
    if not task_dir.exists():
        return {**row, "status": "no_task_dir"}
    meta = yaml.safe_load((task_dir / "task.yaml").read_text())
    spec, suite = ctx["specs"][meta["repo"]], ctx["suites"].get(meta["repo"], {"paths": ["tests"]})
    ref = reference(task_dir, meta, spec, suite, a)
    if ref is None:
        return {**row, "status": "reference_failed"}
    row.update(ref_passing=len(ref["passing"]), ref_flaky=len(ref["flaky"]))
    if patch is None:
        return {**row, "status": "reference_only"}
    logdir = ctx["out"] / "logs"
    logdir.mkdir(parents=True, exist_ok=True)
    if a.from_logs:
        log = logdir / f"{iid}.log"
        section = vt.test_section(log.read_text(errors="replace")) if log.exists() else None
        res = None if section is None else vt.parse_log(section)
    else:
        script = suite_script(meta, spec, suite, patch, (task_dir / "test.patch").read_text(), a.xdist)
        vt.say(f"[{iid}] candidate run")
        res, _ = vt.run_tests(meta["image"], script, logdir / f"{iid}.log", a.timeout, False)
    if res is None:
        return {**row, "status": "candidate_failed (patch did not apply or tests did not run)"}
    renamed = match_renamed(ref, res)
    status = {t: res.get(renamed.get(t, t)) for t in ref["passing"]}
    broken = [t for t in ref["passing"] if status[t] not in vt.PASS]
    (ctx["out"] / f"{iid}.json").write_text(json.dumps(
        {"broken": broken, "status": {t: status[t] for t in broken}, "renamed": renamed}, indent=1))
    return {**row, "broken": len(broken), "l1_pass": bool(l0) and not broken, "status": "ok"}


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--run", help="run folder with preds.json (+ results_*.json from the harness)")
    ap.add_argument("--tasks", default=str(HERE.parent / "validation" / "nca-tasks"))
    ap.add_argument("--specs", default=str(HERE.parent / "validation" / "repo_specs.yaml"))
    ap.add_argument("--suites", default=str(HERE / "full_suite.yaml"))
    ap.add_argument("--ids", nargs="*")
    ap.add_argument("--all", action="store_true", help="every non-empty patch, not only L0-resolved ones")
    ap.add_argument("--ref-only", action="store_true", help="only compute the gold references")
    ap.add_argument("--from-logs", action="store_true", help="compare again using the saved candidate logs")
    ap.add_argument("--ref-runs", type=int, default=2)
    ap.add_argument("--force-ref", action="store_true")
    ap.add_argument("--xdist", type=int, default=4, help="pytest -n N when xdist is installed (0 = off)")
    ap.add_argument("--timeout", type=int, default=3600)
    ap.add_argument("--jobs", type=int, default=2)
    a = ap.parse_args()

    ctx = {"specs": yaml.safe_load(open(a.specs)), "suites": yaml.safe_load(open(a.suites)) or {}}
    work: list[tuple[str, str | None, bool | None]] = []
    if a.ref_only:
        ids = a.ids or sorted(p.name for p in (Path(a.tasks) / "tasks").iterdir() if p.is_dir())
        work = [(i, None, None) for i in ids]
        ctx["out"] = Path(a.tasks) / "_l1_ref"
    else:
        if not a.run:
            sys.exit("--run is required (or use --ref-only)")
        run = Path(a.run)
        preds = json.loads((run / "preds.json").read_text())
        res_files = sorted(run.glob("results_*.json"), key=lambda p: p.stat().st_mtime)
        resolved = set(json.loads(res_files[-1].read_text()).get("resolved_ids", [])) if res_files else set()
        if not res_files:
            print("WARNING: no results_*.json in the run folder: L0 unknown, use --all")
        for iid, p in sorted(preds.items()):
            patch = p.get("model_patch") or ""   # not stripped: a blank last context line is part of the patch
            if a.ids and iid not in a.ids:
                continue
            if not patch.strip() or (not a.all and iid not in resolved):
                continue
            work.append((iid, patch, iid in resolved))
        ctx["out"] = run / "l1"
    ctx["out"].mkdir(parents=True, exist_ok=True)
    print(f"{len(work)} task(s): " + " ".join(w[0] for w in work))

    rows = []
    with cf.ThreadPoolExecutor(max_workers=a.jobs) as ex:
        futs = [ex.submit(check, iid, patch, l0, ctx, a) for iid, patch, l0 in work]
        for f in cf.as_completed(futs):
            r = f.result()
            vt.say(f"[{r['instance_id']}] {r['status']} broken={r['broken']} l1_pass={r['l1_pass']}")
            rows.append(r)
    if not a.ref_only:
        with open(Path(a.run) / "l1_summary.csv", "w", newline="") as f:
            w = csv.DictWriter(f, fieldnames=list(rows[0]) if rows else ["instance_id"])
            w.writeheader()
            w.writerows(sorted(rows, key=lambda r: r["instance_id"]))
        print(f"written: {Path(a.run) / 'l1_summary.csv'}")


if __name__ == "__main__":
    main()
