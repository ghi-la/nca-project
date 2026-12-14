#!/usr/bin/env python3
"""Figure of the report: plausible patches per run, split by what the stricter checks say about them.

    uv run --no-project --with matplotlib python analysis/plot_validation.py      # from local/
Writes ../report/final/figures/validation.pdf. Numbers come from the run folders and the inspection files.
Where the authors differ, the joint decision in inspection/final_decisions.csv counts (make_inspection.py --final); patches still without
one are grey.
"""
import csv
import json
import subprocess
from pathlib import Path

from make_inspection import final_labels

import matplotlib
matplotlib.use("pdf")
import matplotlib.pyplot as plt  # noqa: E402
from matplotlib import font_manager  # noqa: E402

LOCAL = Path(__file__).resolve().parent.parent
OUT = LOCAL / "report/final/figures/validation.pdf"
RUNS = [("Our benchmark (91 tasks)", 91, LOCAL / "inspection",
         [("GPT-6 Luna, low", "luna_nca_full"), ("GPT-6 Luna, medium", "luna_nca_medium"), ("Qwen3.8-27B, medium", "qwen_nca_64k")]),
        ("Verified sample (40 tasks)", 40, LOCAL / "inspection/verified",
         [("GPT-6 Luna, low", "luna_verified"), ("GPT-6 Luna, medium", "luna_verified_medium"),
          ("Qwen3.8-27B, medium", "qwen_verified_64k_corrected")])]
PARTS = [("judged correct", "#257de0"), ("incorrect, found only by inspection", "#f47230"),
         ("incorrect, also caught by the full test suite (L1)", "#00b894"), ("uncertain", "#f2c14e"), ("not decided yet", "#bdbdbd")]
INK, MUTED = "#191919", "#666666"


def split(run, folder):
    """-> (correct, incorrect found only by inspection, incorrect and caught by L1, uncertain, not decided), or None without results."""
    files = sorted((LOCAL / "runs" / run).glob("results_*.json"), key=lambda p: p.stat().st_mtime)
    if not files:
        return None
    ids = set(json.loads(files[-1].read_text())["resolved_ids"])
    final = {k[0]: v for k, v in final_labels(folder).items() if k[1] == run}
    caught = set()
    for name in ("l1_summary.csv", "l1_patchdiff.csv"):  # ours; Verified, where a run without a usable environment has another status
        path = LOCAL / "runs" / run / name
        if path.exists():
            caught |= {r["instance_id"] for r in csv.DictReader(open(path)) if r["broken"] not in ("", "0") and r["status"] != "inconclusive_env"}
    by = {lab: {i for i in ids if final.get(i) and final[i][0] == lab} for lab in ("correct", "incorrect", "uncertain")}
    return (len(by["correct"]), len(by["incorrect"] - caught), len(by["incorrect"] & caught), len(by["uncertain"]),
            len(ids) - sum(map(len, by.values())))


def main():
    try:  # the font of the report, if TeX Live is installed
        for face in ("regular", "bold", "italic"):
            font_manager.fontManager.addfont(subprocess.run(["kpsewhich", f"lmroman10-{face}.otf"], capture_output=True, text=True,
                                                            check=True).stdout.strip())
    except (OSError, subprocess.CalledProcessError):
        pass
    plt.rcParams.update({"font.family": "serif", "font.serif": ["Latin Modern Roman", "CMU Serif", "DejaVu Serif"], "font.size": 9.5,
                         "pdf.fonttype": 42, "axes.unicode_minus": False})
    fig, ax = plt.subplots(figsize=(6.3, 2.55))
    y, ticks, names, used = 0.0, [], [], set()
    for title, total, folder, runs in RUNS:
        ax.text(0, y - 0.72, title, color=INK, fontsize=9.5, fontweight="bold", va="center")
        for label, run in runs:
            parts = split(run, folder)
            ticks.append(y)
            names.append(label)
            if parts is None:
                ax.text(0.4, y, "pending", color=MUTED, va="center", style="italic")
            else:
                x = 0.0
                for (part, color), n in zip(PARTS, parts):
                    if n:
                        width = 100 * n / total
                        ax.barh(y, width, left=x, height=0.58, color=color, edgecolor="white", linewidth=1.2)
                        x += width
                        used.add(part)
                n = sum(parts)
                note = f"{n} accepted, {parts[0]} correct" + (f", {parts[4]} open" if parts[4] else "")
                ax.text(x + 0.5, y, note, color=INK, va="center")
            y += 1
        y += 0.95
    ax.set_yticks(ticks, names)
    ax.invert_yaxis()
    ax.set_xlim(0, 45)
    ax.set_xlabel("Tasks whose patch passes the official tests (%)", color=MUTED)
    ax.tick_params(axis="x", colors=MUTED, length=0)
    ax.tick_params(axis="y", colors=INK, length=0)
    ax.grid(axis="x", color="#e4e4e4", linewidth=0.6)
    ax.set_axisbelow(True)
    for side in ("top", "right", "bottom"):
        ax.spines[side].set_visible(False)
    ax.spines["left"].set_color("#bdbdbd")
    handles = [plt.Rectangle((0, 0), 1, 1, color=c) for p, c in PARTS if p in used]
    fig.legend(handles, [p for p, _ in PARTS if p in used], loc="lower center", ncol=2, frameon=False, fontsize=9, handlelength=1,
               handleheight=0.9, columnspacing=1.6, bbox_to_anchor=(0.5, -0.26))
    OUT.parent.mkdir(exist_ok=True)
    fig.savefig(OUT, bbox_inches="tight", metadata={"CreationDate": None})
    print(OUT)


if __name__ == "__main__":
    main()
