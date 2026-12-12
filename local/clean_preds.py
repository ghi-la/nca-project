#!/usr/bin/env python3
"""Remove tasks that stopped for a technical reason (tunnel down, server ended, image missing) from preds.json,
so that the next launch repeats them: mini-swe-agent saves them with an empty patch and would otherwise skip them.

    python3 clean_preds.py runs/qwen_nca_64k            # only list them
    python3 clean_preds.py runs/qwen_nca_64k --apply    # remove them (a copy stays in preds.json.bak)

Kept, because they are outcomes of the agent: Submitted, LimitsExceeded, ContextWindowExceededError.
"""
import json
import shutil
import sys
from pathlib import Path

KEEP = {"Submitted", "LimitsExceeded", "ContextWindowExceededError"}


def main():
    args = [a for a in sys.argv[1:] if a != "--apply"]
    if len(args) != 1:
        sys.exit(__doc__)
    preds_file = Path(args[0]) / "preds.json"
    if not preds_file.exists():
        print("no preds.json yet: nothing to clean")
        return
    preds = json.loads(preds_file.read_text())
    bad = {}
    for iid in preds:
        traj = preds_file.parent / iid / f"{iid}.traj.json"
        status = json.loads(traj.read_text())["info"].get("exit_status") if traj.exists() else "no trajectory"
        if status not in KEEP:
            bad[iid] = status
    for iid, status in bad.items():
        print(f"{iid}: {status}")
    print(f"{len(bad)} of {len(preds)} tasks to repeat")
    if bad and "--apply" in sys.argv:
        shutil.copy(preds_file, preds_file.with_suffix(".json.bak"))
        preds_file.write_text(json.dumps({k: v for k, v in preds.items() if k not in bad}, indent=2))
        print("removed from preds.json")


if __name__ == "__main__":
    main()
