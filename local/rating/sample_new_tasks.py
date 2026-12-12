#!/usr/bin/env python3
"""Draw the new tasks for the second rating round and write both authors' blank rating files (stdlib only).

Run ONCE, after the benchmark is frozen (the pool is every valid task not rated in the first round):
    python3 sample_new_tasks.py                # 30 tasks, seed 42
Writes: sample_v2.csv (the drawn tasks), rating_matteo_v2.csv, rating_sasha_v2.csv (same tasks, same order)
Refuses to overwrite existing files, so a started rating cannot be lost.
"""
import argparse
import csv
import json
import random
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
OUT = [HERE / n for n in ("sample_v2.csv", "rating_matteo_v2.csv", "rating_sasha_v2.csv")]


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--n", type=int, default=30)
    ap.add_argument("--seed", type=int, default=42)
    a = ap.parse_args()
    exists = [p.name for p in OUT if p.exists()]
    if exists:
        sys.exit(f"already there, not overwritten: {', '.join(exists)}")
    valid = {json.loads(l)["instance_id"] for l in open(HERE.parent / "validation/nca-tasks/dataset/test.jsonl")}
    first = {r["instance_id"] for r in csv.DictReader(open(HERE / "rating_consensus.csv"))}
    pool = sorted(valid - first)
    if len(pool) < a.n:
        sys.exit(f"only {len(pool)} new tasks, cannot draw {a.n}")
    drawn = random.Random(a.seed).sample(pool, a.n)
    with open(OUT[0], "w", newline="") as f:
        csv.writer(f).writerows([["instance_id"], *[[i] for i in drawn]])
    for p in OUT[1:]:
        with open(p, "w", newline="") as f:
            csv.writer(f).writerows([["instance_id", "spec_score", "tests_score", "notes"], *[[i, "", "", ""] for i in drawn]])
    print(f"drew {a.n} of {len(pool)} new valid tasks (seed {a.seed})")


if __name__ == "__main__":
    main()
