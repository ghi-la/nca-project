# Neural Code Analysis - Project

> Authors: Ghilardini Matteo, Toscano Sasha

*Trust by Evidence, Not by Authorship: Auditing a New Issue-Solving Benchmark with PatchDiff*

We build a pilot benchmark of 91 recent, multi-file Python issues in the SWE-bench format and audit it with checks that do not depend on
who built it: a manual rating of issues and tests on the SWE-bench Verified scales, the full developer test suite (L1), and, on a sample of
SWE-bench Verified, differential testing with PatchDiff (L2). Two models, GPT-6 Luna and Qwen3.8-27B, run in the same agent on both benchmarks.

- **Final report**: `local/report/final/` (LaTeX; build with `latexmk -pdf -outdir=build main.tex`)
- **Midway report**: [local/report/Ghilardini_Toscano_Midway_report.pdf](local/report/Ghilardini_Toscano_Midway_report.pdf)
- **Benchmark statistics**: [local/analysis/benchmark_stats.md](local/analysis/benchmark_stats.md)

## What is in the repository

| Folder | Content |
|---|---|
| `local/mining/` | Repository search (`find_repos.py`), output of the SWE-bench collection pipeline, pre-filter (`prefilter.py`) → `candidates.jsonl` |
| `local/validation/` | Validation tool (`validate_tasks.py`), install specs per repository (`repo_specs.yaml`, `repo_specs_timeout.yaml`), **the benchmark** (`nca-tasks/`, a SWE-bench task repository) |
| `local/rating/` | Rubric and decision rules (`RUBRIC.md`), one sheet per task (`kit/`), the ratings, agreement (`kappa.py`) and final selection (`selection_final.csv`) |
| `local/runs/` | Agent runs: one trajectory per task, `preds.json` (patches), `results_*.json` (official harness, L0), `l1_summary.csv` and `l1/` (L1) |
| `local/evaluation/` | L1: full developer test suite (`l1_full_suite.py`, test folders in `full_suite.yaml`) |
| `local/patchdiff/` | PatchDiff set-up and adapter for our runs on Verified (L2) |
| `local/inspection/` | Manual inspection of plausible patches: instructions, one sheet per patch, the authors' labels |
| `local/analysis/` | Verified sample, benchmark statistics, run summaries |
| `scratch/agent/` | SLURM scripts that serve Qwen with vLLM on the USI cluster |

The runs used in the report:

| Run folder | Benchmark | Model | Notes |
|---|---|---|---|
| `luna_nca_full` | ours, 91 tasks | GPT-6 Luna, low effort | |
| `luna_nca_medium` | ours, 91 tasks | GPT-6 Luna, medium effort | the last 7 tasks were repeated after the $1 cap |
| `qwen_nca_64k` | ours, 91 tasks | Qwen3.8-27B, medium, 64k context | sandbox without network |
| `luna_verified` | Verified sample, 40 tasks | GPT-6 Luna, low effort | `l1_patchdiff.csv` = L1 through PatchDiff |
| `qwen_verified_64k_corrected` | Verified sample, 40 tasks | Qwen3.8-27B, 64k context | `qwen_verified_64k` with the 9 tasks that downloaded project code replaced by their offline rerun (`qwen_verified_64k_offline`) |

`qwen_nca` and `qwen_verified` (32k context, sandbox with network) are kept for transparency but are **not** used: Qwen downloaded newer
project code, in some tasks the fix itself, and the 32k context ended about half of the runs on our tasks.

## Requirements

- macOS or Linux with Docker (images are `linux/amd64`; on Apple silicon they run emulated), `uv`, Python 3.12, and about 150 GB of free disk
  (the 91 task images take about 100 GB).
- Two tools next to this repository, in the same folder (`$NCA_ROOT`):
  - [SWE-bench](https://github.com/SWE-bench/SWE-bench) at commit `02e7a74` (package 5.0.2), in `tools/SWE-bench` with its own `.venv`;
  - [mini-SWE-agent](https://github.com/SWE-agent/mini-swe-agent) at commit `bc85a45` (v2.2.8), in `tools/mini-swe-agent` with its own `.venv`.
- For the paid model: an OpenAI API key in `~/.nca_openai` (`export OPENAI_API_KEY=...`, `chmod 600`). For mining: a GitHub token in `~/.nca_github`.
- For Qwen: an account on the USI cluster (`bre.usi.ch`), reached through the USI VPN.

```bash
export NCA_ROOT=~/NCA            # the folder that contains nca-project/ and tools/
cd $NCA_ROOT/nca-project/local
source $NCA_ROOT/tools/SWE-bench/.venv/bin/activate    # for the Python steps below, unless they say otherwise
```

## Replicating the study

Every step below can be skipped: its output is committed. Commands run from `local/` unless they say otherwise.

### 1. Mining candidate tasks
```bash
cd mining
python find_repos.py --since 2026-05-15 --min-stars 500 --max-repos 300 --out repos_candidates.csv   # then choose repos.txt by hand
swebench dataset collect $(cat repos.txt) --path-prs prs --path-tasks tasks --cutoff-date 20260515 --max-pulls 300
python prefilter.py                                                       # -> candidates.jsonl (187 candidates)
```

### 2. Building and validating the tasks
For each candidate the tool builds a Docker image with the repository at its base commit, runs the tests of the pull request three times
without and three times with the gold patch, and keeps the tasks with a stable fail-to-pass test.
```bash
cd validation
python validate_tasks.py --repos psf/black scrapy/scrapy celery/celery PrefectHQ/fastmcp modelcontextprotocol/python-sdk --jobs 2
python validate_tasks.py --specs repo_specs_timeout.yaml --force --ids scrapy__scrapy-8327 scrapy__scrapy-8435   # tests that hang without the fix
swebench dataset check nca-tasks
swebench eval nca-tasks --gold --task-repo nca-tasks -r gold-nca -j 2        # every gold patch must be resolved (91/91)
```
The benchmark is `validation/nca-tasks/`: `tasks/<id>/` (Dockerfile, eval.sh, gold and test patch, issue, `tests.json`) and
`dataset/test.jsonl` for the agent. The image names follow the SWE-bench convention, so the official harness evaluates our tasks unchanged.

### 3. Rating issues and tests
```bash
cd rating
python3 make_rating_kit.py                                  # one sheet per task in kit/
python3 sample_new_tasks.py                                 # once: the 30 new tasks of round 2 (seed 42)
python3 kappa.py rating_matteo.csv rating_sasha.csv         # agreement + selection_*.csv (keep / drop / discuss)
python3 discuss_sheet.py selection_matteo_vs_sasha.csv      # sheet for the disputed tasks
```
The final labels are in `selection_final.csv` (`final` column); the decision rules are in `RUBRIC.md`.

### 4. Running the agents
```bash
export T=$PWD/validation/nca-tasks
# GPT-6 Luna on our tasks (every run stops at $1; run the same command again to resume)
env SUBSET=$T/dataset SPLIT=test TASK_REPO=$T SLICE=0:91 OUT=luna_nca_full ./run_luna.sh
env REASONING_EFFORT=medium SUBSET=$T/dataset SPLIT=test TASK_REPO=$T SLICE=0:91 OUT=luna_nca_medium ./run_luna.sh
# GPT-6 Luna on the Verified sample (40 tasks drawn by analysis/make_verified_sample.py, seed 42)
bash analysis/verified_pull_all.sh
env FILTER="$(cat analysis/verified_filter_all.txt)" OUT=luna_verified ./run_luna.sh
```
`run_luna.sh` runs mini-SWE-agent (75 steps, $0.30 per task) and then the official harness; the agent's sandbox has no network unless
`NETWORK=bridge`. Offline is the safe default, but it is not how every reported run was made: to reproduce the conditions in
Table 2 of the report, run Luna at low effort (both benchmarks) and at medium effort (our tasks) with `NETWORK=bridge`, and Luna at medium
effort on the Verified sample with the default `NETWORK=none`. Qwen's runs on our tasks and its 9 repeated Verified runs were offline; its
other 31 Verified runs were online.
For Qwen, start vLLM on the cluster and open a tunnel (VPN on), then run the agent on the Mac:
```bash
# on the cluster, after copying scratch/ there (paths inside the script point to our scratch folder)
sbatch --export=ALL,MAX_MODEL_LEN=65536 serve_qwen.slurm                 # then read the node name with: squeue --me
# on the Mac, in a separate terminal
ssh -N -o ServerAliveInterval=30 -L 8200:<node>:8200 <user>@usi.ch@bre.usi.ch
curl -s localhost:8200/v1/models                                         # must show "max_model_len":65536
API_BASE=http://localhost:8200/v1 WORKERS=8 ./run_qwen_64k.sh full       # our tasks -> runs/qwen_nca_64k (patches only)
env FILTER="$(cat analysis/verified_filter_all.txt)" OUT=qwen_verified_64k ./run_qwen.sh
```
A job lasts 3h50. If it ends or the tunnel drops, `python3 clean_preds.py runs/<run> --apply` removes the interrupted tasks; then run the
same command again. `scratch/agent/QWEN_64K.md` describes the set-up step by step.

### 5. L0: official evaluation
`run_luna.sh` already evaluates its patches. For patches produced without evaluation (Qwen), from `$NCA_ROOT/tools/SWE-bench`:
```bash
swebench eval $T/dataset -p $NCA_ROOT/nca-project/local/runs/qwen_nca_64k/preds.json --task-repo $T -r qwen_nca_64k -j 2
```
The harness deletes and rebuilds each image first, so Docker must reach its registry and the package indexes while it runs.

### 6. L1: full developer test suite
```bash
cd evaluation
python l1_full_suite.py --run ../runs/luna_nca_full                     # plausible patches only; -> l1_summary.csv, l1/
```
The reference is the suite with the gold patch, run twice (cached in `validation/nca-tasks/_l1_ref/`). A patch fails L1 if a test that
always passes with the gold patch does not pass with it. On Verified, L1 comes from PatchDiff's `-o` mode (next step).

### 7. L2: PatchDiff on the Verified sample
```bash
bash patchdiff/setup_patchdiff.sh                                        # PatchDiff and the old SWE-bench 2.0.12 it needs
python3 patchdiff/to_patchdiff.py --run runs/luna_verified --name LunaLow
cd $NCA_ROOT/tools/PatchDiff && source .venv/bin/activate
python -m src.framework -o -t LunaLow --remove_image                     # L1: all developer tests
python -m src.framework -t LunaLow -n 10 -r 2 --remove_image             # L2: differentiating tests
cd - && python3 patchdiff/summarize_testall.py --name LunaLow --run runs/luna_verified
```
PatchDiff runs only on SWE-bench Verified (see the report). In our runs its test generator is Qwen through the same tunnel, because
gpt-4o-mini was not available in our OpenAI project.

### 8. Manual inspection and analysis
```bash
python3 analysis/make_inspection.py luna_nca_medium luna_nca_full qwen_nca_64k   # one sheet per plausible patch
python3 analysis/make_inspection.py --compare                                     # agreement, once both authors are done
# the same for the Verified sample: add --verified (making the sheets needs the SWE-bench venv, see the script)
python3 analysis/make_inspection.py --final                                       # joint decisions (inspection/final_decisions.csv) and final counts
uv run --no-project --with matplotlib python analysis/plot_validation.py          # figure of the report
python analysis/benchmark_stats.py --run runs/luna_nca_full --selection rating/selection_final.csv
python3 analysis/summarize_runs.py --keep rating/selection_final.csv luna_nca_full luna_nca_medium qwen_nca_64k   # run names only
```

## Practical notes
- **Cost.** GPT-6 Luna cost about $0.30 (low) and $1.10 (medium) for the 91 tasks, and $0.09 (low) and $0.21 (medium) for the 40 Verified tasks. Qwen is free on the cluster.
- **Sandbox network.** Keep `NETWORK=none` (the default): with network access, agents can download the fix.
- **Time.** On an Apple M4 Pro, validating a task takes 1–4 minutes, a Luna run on 91 tasks about 40 minutes, a Qwen run about 4 hours.
- **Paths.** Scripts look for the tools in `$NCA_ROOT/tools`; set `NCA_ROOT` if your layout differs.
