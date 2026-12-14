#!/usr/bin/env python3
"""Manual inspection of plausible patches (L0 resolved), on our benchmark and on the Verified sample.

    python3 make_inspection.py luna_nca_medium luna_nca_full     # sheets + blank files; run again to add runs
    python3 make_inspection.py --compare                         # agreement, after both authors have finished
Verified sample (making the sheets needs `datasets`: use the SWE-bench venv; comparing does not):
    ../../tools/SWE-bench/.venv/bin/python analysis/make_inspection.py --verified luna_verified qwen_verified_64k_corrected
    python3 analysis/make_inspection.py --verified --compare
After --compare on both benchmarks:
    python3 analysis/make_inspection.py --final                  # lists the disputed patches, then the final counts per run

Writes in ../inspection/ (../inspection/verified/ with --verified):
  sheets/<instance_id>__<run>.md    issue, agent patch, L1 result, gold patch, test patch
  inspection_matteo.csv, inspection_sasha.csv    one row per patch; rows already there are never changed
  agreement.md                      with --compare
  ../inspection/final_decisions.csv    with --final: one row per patch with a different label or category, both benchmarks.
                                    The authors fill in label, category and reason together; their own files stay as they were.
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
BENCHMARKS = {"ours": OUT, "verified": OUT / "verified"}
DECISIONS = OUT / "final_decisions.csv"
RATERS = ("matteo", "sasha")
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


def files(out):
    return {n: out / f"inspection_{n}.csv" for n in RATERS}


def our_tasks():
    return {t["instance_id"]: t for t in map(json.loads, open(LOCAL / "validation/nca-tasks/dataset/test.jsonl"))}


def verified_tasks():
    from datasets import load_dataset  # only here: needs the SWE-bench venv

    tasks = {}
    for t in load_dataset("princeton-nlp/SWE-bench_Verified", split="test"):
        number = t["instance_id"].rsplit("-", 1)[1]  # in SWE-bench the number is the one of the pull request
        tasks[t["instance_id"]] = {**t, "issue_numbers": [], "pull_number": number,
                                   "image_name": "swebench/sweb.eval.x86_64." + t["instance_id"].replace("__", "_1776_").lower()}
    return tasks


def patchdiff_l1(folder):
    """L1 on Verified comes from PatchDiff's -o mode (patchdiff/summarize_testall.py)."""
    out = {}
    for r in rows_of(folder / "l1_patchdiff.csv"):
        if r["status"] == "pass":
            out[r["instance_id"]] = f"No test broken, out of {r['oracle_passed']} that pass with the gold patch (PatchDiff, -o)."
        elif r["status"] == "fail":
            out[r["instance_id"]] = f"**{r['broken']} tests** pass with the gold patch and not with this one (PatchDiff, -o)."
        else:
            out[r["instance_id"]] = f"Not measurable in PatchDiff's environment ({r['status']})."
    return out


def inspected_patches(out, runs):
    """(task, patch) -> run, for the patches of other runs that are already in the inspection files."""
    preds, seen = {}, {}
    for r in rows_of(files(out)["matteo"]):
        if r["run"] not in runs:
            if r["run"] not in preds:
                preds[r["run"]] = json.loads((LOCAL / "runs" / r["run"] / "preds.json").read_text())
            seen.setdefault((r["instance_id"], preds[r["run"]][r["instance_id"]]["model_patch"].strip()), r["run"])
    return seen


def make(runs, out, verified):
    tasks = verified_tasks() if verified else our_tasks()
    seen = inspected_patches(out, runs)
    (out / "sheets").mkdir(parents=True, exist_ok=True)
    items = []
    for run in runs:
        folder = LOCAL / "runs" / run
        preds = json.loads((folder / "preds.json").read_text())
        l1 = {r["instance_id"]: r for r in rows_of(folder / "l1_summary.csv")}
        l1_pd = patchdiff_l1(folder) if verified else {}
        for iid in newest_results(run)["resolved_ids"]:
            t, r = tasks[iid], l1.get(iid, {})
            f2p, p2p = json.loads(t["FAIL_TO_PASS"]), json.loads(t["PASS_TO_PASS"])
            if verified:
                l1_text = l1_pd.get(iid, "Not measured yet.")
                source = "L1" if l1_text.startswith("**") else "L0-only"
            elif r.get("status") != "ok":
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
            twin = seen.get((iid, preds[iid]["model_patch"].strip()))
            same = [f"- **Identical to the patch of `{twin}`, already inspected: copy your own label, category and notes from that row.**"]
            md = [f"# {iid} ({run})", "", *[f"- {x}" for x in links], f"- image: `{t['image_name']}`", *(same if twin else []), "",
                  "## 1. Issue", "", t["problem_statement"].rstrip(), "",
                  "## 2. Patch of the agent", "", fence(preds[iid]["model_patch"]), "",
                  "## 3. Full test suite (L1)", "", l1_text, "",
                  "## 4. Gold patch", "", fence(t["patch"]), "",
                  f"## 5. Test patch ({len(f2p)} fail-to-pass, {len(p2p)} pass-to-pass tests)", "", fence(t["test_patch"]), ""]
            (out / "sheets" / f"{iid}__{run}.md").write_text("\n".join(md))
            items.append({"instance_id": iid, "run": run, "source": source, "label": "", "category": "", "notes": ""})
    items.sort(key=lambda x: (x["instance_id"], x["run"]))
    for name, path in files(out).items():
        old = rows_of(path)
        have = {(r["instance_id"], r["run"]) for r in old}
        new = [x for x in items if (x["instance_id"], x["run"]) not in have]
        with open(path, "w", newline="") as f:
            w = csv.DictWriter(f, fieldnames=FIELDS)
            w.writeheader()
            w.writerows(old + new)
        print(f"{path.name}: {len(old)} rows kept, {len(new)} added")
    print(f"{len(items)} sheets in {out / 'sheets'}")


def compare(out):
    sys.path.insert(0, str(LOCAL / "rating"))
    from kappa import cohen_kappa

    data = {}
    for name, path in files(out).items():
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
    (out / "agreement.md").write_text("\n".join(md) + "\n")
    print("\n".join(md))


def valid(label, cat):
    return label in LABELS and (cat in CATEGORIES if label == "incorrect" else not cat)


def final_labels(out):
    """(task, run) -> (label, category) of one benchmark: what both authors wrote, or their joint decision where they differ.
    Where only the category is still to decide it is ""; where the label is, the value is None."""
    a, b = [{(r["instance_id"], r["run"]): (r["label"].strip(), r["category"].strip()) for r in rows_of(p)} for p in files(out).values()]
    if set(a) != set(b):
        sys.exit(f"{out}: the two files do not list the same patches")
    joint = {(r["instance_id"], r["run"]): (r["label"].strip(), r["category"].strip()) for r in rows_of(DECISIONS)}
    final = {}
    for k in a:
        final[k] = a[k] if a[k] == b[k] and a[k][0] else joint.get(k, ("", ""))
        if not final[k][0]:
            final[k] = (a[k][0], "") if a[k][0] and a[k][0] == b[k][0] else None
        elif not valid(*final[k]):
            sys.exit(f"{DECISIONS.name}, {' '.join(k)}: not a valid label and category: {final[k]}")
    return final


def finalise():
    old = rows_of(DECISIONS)
    have, new = {(r["instance_id"], r["run"]) for r in old}, []
    for bench, out in BENCHMARKS.items():
        a, b = [{(r["instance_id"], r["run"]): f"{r['label'].strip()} {r['category'].strip()}".strip() for r in rows_of(p)}
                for p in files(out).values()]
        new += [{"benchmark": bench, "instance_id": k[0], "run": k[1], "matteo": a[k], "sasha": b[k], "label": "", "category": "", "reason": ""}
                for k in sorted(a) if a[k] != b[k] and k not in have]
    with open(DECISIONS, "w", newline="") as f:
        w = csv.DictWriter(f, fieldnames=["benchmark", "instance_id", "run", "matteo", "sasha", "label", "category", "reason"], lineterminator="\n")
        w.writeheader()
        w.writerows(old + new)
    print(f"{DECISIONS.name}: {len(old)} rows kept, {len(new)} added")
    for bench, out in BENCHMARKS.items():
        final = final_labels(out)
        for run in sorted({k[1] for k in final}):
            v = [x for k, x in final.items() if k[1] == run]
            n = {lab: sum(x is not None and x[0] == lab for x in v) for lab in LABELS}
            cats = {c: sum(x is not None and x[1] == c for x in v) for c in CATEGORIES}
            cats["(category to decide)"] = sum(x is not None and x[0] == "incorrect" and not x[1] for x in v)
            print(f"{bench:9} {run:28} {len(v):3} patches: " + ", ".join(f"{n[x]} {x}" for x in LABELS)
                  + f", {v.count(None)} to decide | " + ", ".join(f"{c} {m}" for c, m in cats.items() if m))


if __name__ == "__main__":
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("runs", nargs="*", help="run folders in ../runs")
    ap.add_argument("--compare", action="store_true")
    ap.add_argument("--final", action="store_true", help="joint decisions and final counts, both benchmarks")
    ap.add_argument("--verified", action="store_true", help="the runs are on the SWE-bench Verified sample")
    args = ap.parse_args()
    folder = OUT / "verified" if args.verified else OUT
    if args.final:
        finalise()
    elif args.compare:
        compare(folder)
    elif args.runs:
        make(args.runs, folder, args.verified)
    else:
        ap.print_help()
