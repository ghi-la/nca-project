# Manual inspection of plausible patches

A plausible patch passes the tests of its task (L0). Here each author decides, **separately**, whether it really solves the issue.
One row per patch in `inspection_<name>.csv`, one sheet per patch in `sheets/`.

## How to judge a patch
1. Read the issue and write down for yourself what a fix must do.
2. Read the agent's patch. Does it do that for every input the issue covers, without breaking something else?
3. Look at the L1 result: a broken test is a strong hint, not a proof.
4. Compare with the gold patch. **A difference is not an error by itself**: ask whether the issue, the existing behaviour or the
   documentation decides which of the two is right.

## `label`
- `correct`: satisfies the requirements of the issue without introducing errors.
- `incorrect`: it does not; choose a category below.
- `uncertain`: the two patches behave differently and nothing in the issue or the repository says which behaviour is right.

## `category` (only for `incorrect`)
- `regressive`: solves the issue, but breaks existing behaviour that is not part of it.
- `partial_fix`: solves the issue only for some of the valid inputs it describes.
- `irrelevant_change`: solves the issue, but also changes behaviour without any need.
- `erroneous`: contains a clear implementation error that the tests do not reach.

Labels and categories follow Wang et al. (ICSE 2026, Section 4.4).

## `notes`
One or two sentences, always for `incorrect` and `uncertain`: the input or the behaviour that decides.

## Rules
- Do not discuss or push before both have finished. Then: `python3 ../analysis/make_inspection.py --compare`.
- `source` says why the patch is here: `L1` = it breaks at least one test of the full suite, `L0-only` = it breaks none.
- The same task can appear twice, once per run. Judge each patch by itself; the two can differ.
- Edit the CSV in a text editor; put notes that contain a comma between double quotes.
- To try a patch, open a shell in the task's image (the name is in the sheet; the code is in `/testbed`):
  `docker run --rm -it --network none <image> bash`
