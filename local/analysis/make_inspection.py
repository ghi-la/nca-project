#!/usr/bin/env python3
"""Manual inspection of plausible patches (L0 resolved) on our benchmark (stdlib only).

    python3 make_inspection.py luna_nca_medium luna_nca_full     # sheets + blank files; run again to add runs
    python3 make_inspection.py --compare                         # agreement, after both authors have finished

Writes in ../inspection/:
  sheets/<instance_id>__<run>.md    issue, agent patch, L1 result, gold patch, test patch
  inspection_matteo.csv, inspection_sasha.csv    one row per patch; rows already there are never changed
  agreement.md                      with --compare
Labels and categories: INSTRUCTIONS.md (from Wang et al., ICSE 2026, Section 4.4).
"""
import argparse
import csv
import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
LOCAL = HERE.parent
OUT = LOCAL / "inspection"
FILES = {n: OUT / f"inspection_{n}.csv" for n in ("matteo", "sasha")}
FIELDS = ["instance_id", "run", "source", "label", "category", "notes"]
LABELS = ["correct", "incorrect", "uncertain"]
CATEGORIES = ["regressive", "partial_fix", "irrelevant_change", "erroneous"]


def fence(text, lang="diff"):
    ticks = "`" * 3
    while ticks in text:
        ticks += "`"
    return f"{ticks}{lang}\n{text.rstrip()}\n{ticks}"


def rows_of(path):
    return list(csv.DictReader(open(path, newline=""))) if path.exists() else []


def newest_results(run):
    files = sorted((LOCAL / "runs" / run).glob("results_*.json"), key=lambda p: p.stat().st_mtime)
    if not files:
        sys.exit(f"{run}: no results_*.json, evaluate the run first")
    return json.loads(files[-1].read_text())


def make(runs):
    tasks = {t["instance_id"]: t for t in map(json.loads, open(LOCAL / "validation/nca-tasks/dataset/test.jsonl"))}
    (OUT / "sheets").mkdir(parents=True, exist_ok=True)
    items = []
    for run in runs:
        folder = LOCAL / "runs" / run
        preds = json.loads((folder / "preds.json").read_text())
        l1 = {r["instance_id"]: r for r in rows_of(folder / "l1_summary.csv")}
        for iid in newest_results(run)["resolved_ids"]:
            t, r = tasks[iid], l1.get(iid, {})
            f2p, p2p = json.loads(t["FAIL_TO_PASS"]), json.loads(t["PASS_TO_PASS"])
            if r.get("status") != "ok":
                source, l1_text = "L0-only", "Not measured."
            elif r["broken"] == "0":
                source, l1_text = "L0-only", f"No test broken, out of {r['ref_passing']} that pass with the gold patch."
            else:
                source = "L1"
                status = json.loads((folder / "l1" / f"{iid}.json").read_text())["status"]
                l1_text = "\n".join(
                    [f"**{r['broken']} tests** pass with the gold patch and not with this one (out of {r['ref_passing']}). "
                     "`missing` means that no test has this name with this patch. Names with line numbers (`file.md:56-58`) change "
                     "when the patch moves the lines of that file: look for the same test with other numbers in the L1 log.", ""]
                    + [f"- `{n}`: {s or 'missing'}" for n, s in status.items()])
            issues = json.loads(t["issue_numbers"]) if isinstance(t["issue_numbers"], str) else t["issue_numbers"]
            links = [f"https://github.com/{t['repo']}/issues/{n}" for n in issues]
            links.append(f"https://github.com/{t['repo']}/pull/{t['pull_number']} (gold)")
            md = [f"# {iid} ({run})", "", *[f"- {x}" for x in links], f"- image: `{t['image_name']}`", "",
                  "## 1. Issue", "", t["problem_statement"].rstrip(), "",
                  "## 2. Patch of the agent", "", fence(preds[iid]["model_patch"]), "",
                  "## 3. Full test suite (L1)", "", l1_text, "",
                  "## 4. Gold patch", "", fence(t["patch"]), "",
                  f"## 5. Test patch ({len(f2p)} fail-to-pass, {len(p2p)} pass-to-pass tests)", "", fence(t["test_patch"]), ""]
            (OUT / "sheets" / f"{iid}__{run}.md").write_text("\n".join(md))
            items.append({"instance_id": iid, "run": run, "source": source, "label": "", "category": "", "notes": ""})
    items.sort(key=lambda x: (x["instance_id"], x["run"]))
    for name, path in FILES.items():
        old = rows_of(path)
        have = {(r["instance_id"], r["run"]) for r in old}
        new = [x for x in items if (x["instance_id"], x["run"]) not in have]
        with open(path, "w", newline="") as f:
            w = csv.DictWriter(f, fieldnames=FIELDS)
            w.writeheader()
            w.writerows(old + new)
        print(f"{path.name}: {len(old)} rows kept, {len(new)} added")
    print(f"{len(items)} sheets in {OUT / 'sheets'}")


def compare():
    sys.path.insert(0, str(LOCAL / "rating"))
    from kappa import cohen_kappa

    data = {}
    for name, path in FILES.items():
        data[name] = {(r["instance_id"], r["run"]): r for r in rows_of(path)}
        for key, r in data[name].items():
            label, cat = r["label"].strip(), r["category"].strip()
            if label not in LABELS:
                sys.exit(f"{path.name}, {' '.join(key)}: label '{label}' is not one of {', '.join(LABELS)}")
            if (label == "incorrect") != (cat in CATEGORIES) or (label != "incorrect" and cat):
                sys.exit(f"{path.name}, {' '.join(key)}: 'incorrect' needs a category ({', '.join(CATEGORIES)}), other labels none")
    a, b = data["matteo"], data["sasha"]
    if set(a) != set(b):
        sys.exit("the two files do not list the same patches")
    keys = sorted(a)
    la, lb = [a[k]["label"].strip() for k in keys], [b[k]["label"].strip() for k in keys]
    same = sum(x == y for x, y in zip(la, lb))
    md = ["# Manual inspection: agreement", "", f"Patches: {len(keys)}. Same label: {same} ({same / len(keys):.0%}). "
          f"Cohen's kappa: {cohen_kappa([LABELS.index(x) for x in la], [LABELS.index(x) for x in lb], cats=range(len(LABELS))):.2f}.", "", "To discuss:", "",
          "| patch | run | matteo | sasha |", "|---|---|---|---|"]
    for k in keys:
        va, vb = [f"{x[k]['label'].strip()} {x[k]['category'].strip()}".strip() for x in (a, b)]
        if va != vb:
            md.append(f"| {k[0]} | {k[1]} | {va} | {vb} |")
    (OUT / "agreement.md").write_text("\n".join(md) + "\n")
    print("\n".join(md))


if __name__ == "__main__":
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("runs", nargs="*", help="run folders in ../runs")
    ap.add_argument("--compare", action="store_true")
    args = ap.parse_args()
    if args.compare:
        compare()
    elif args.runs:
        make(args.runs)
    else:
        ap.print_help()
