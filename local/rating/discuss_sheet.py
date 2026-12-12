#!/usr/bin/env python3
"""Sheet for the joint discussion of disputed tasks (stdlib only).

Usage:  python discuss_sheet.py [selection_matteo_vs_sasha.csv]
The raters come from the file name: selection_matteo_v2_vs_sasha_v2.csv reads rating_matteo_v2.csv
and rating_sasha_v2.csv (any other name falls back to matteo and sasha).
Writes: DISCUSS.md: for every task whose 'final' column is empty: both raters' scores and notes,
        the LLM rater's (if rating_claude.csv exists, for reference only), collection_error,
        a link to the kit card and empty lines for the agreed scores.
After the meeting: write keep/drop in the 'final' column of the selection CSV and the agreed
scores in rating_consensus.csv (instance_id,spec_score,tests_score,notes).
"""
import csv
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent


def load(name):
    p = HERE / name
    return {r["instance_id"]: r for r in csv.DictReader(open(p))} if p.exists() else {}


def main():
    sel_path = HERE / (sys.argv[1] if len(sys.argv) > 1 else "selection_matteo_vs_sasha.csv")
    sel = list(csv.DictReader(open(sel_path)))
    pair = sel_path.stem.removeprefix("selection_").split("_vs_")
    names = pair if len(pair) == 2 else ["matteo", "sasha"]
    raters = {n: load(f"rating_{n}.csv") for n in dict.fromkeys([*names, "claude"])}
    report = {}
    rp = HERE.parent / "validation" / "nca-tasks" / "validation_report.csv"
    if rp.exists():
        report = {r["instance_id"]: r for r in csv.DictReader(open(rp))}
    todo = [r for r in sel if not r.get("final", "").strip()]
    for n in names:
        missing = [r["instance_id"] for r in todo if r["instance_id"] not in raters[n]]
        if missing:
            sys.exit(f"rating_{n}.csv has no scores for: {', '.join(missing)}")
    out = [f"# Disputed tasks ({len(todo)}), from {sel_path.name}", "",
           "Rule of thumb from RUBRIC.md (section 'Decision rules v2'): apply the rubric example literally;",
           "a test that needs a name/message/signature the issue does not give is tests_score >= 2,",
           "unless that name is the only natural choice given the existing code.", ""]
    for r in todo:
        iid = r["instance_id"]
        ce = report.get(iid, {}).get("collection_error") or "n/a"
        out += [f"## {iid}", f"kit: [kit/{iid}.md](kit/{iid}.md) · collection_error: {ce}", "",
                "| rater | spec | tests | notes |", "|---|---|---|---|"]
        for n, rows in raters.items():
            x = rows.get(iid)
            if x:
                tag = n + (" (LLM, reference only)" if n == "claude" else "")
                note = (x.get("notes") or "").replace("|", "/").replace("\n", " ")
                out.append(f"| {tag} | {x['spec_score']} | {x['tests_score']} | {note} |")
        out += ["", "Agreed: spec = __ · tests = __ · final = keep / drop · reason: ", ""]
    (HERE / "DISCUSS.md").write_text("\n".join(out) + "\n")
    print(f"written: {HERE / 'DISCUSS.md'} ({len(todo)} tasks)")


if __name__ == "__main__":
    main()
