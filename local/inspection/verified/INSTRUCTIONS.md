# Manual inspection of plausible patches: Verified sample

Same method, labels and categories as for our tasks: read [../INSTRUCTIONS.md](../INSTRUCTIONS.md) first. Work in this folder:
one row per patch in `inspection_<name>.csv`, one sheet per patch in `sheets/`. Work separately until both have finished, then:

    python3 analysis/make_inspection.py --verified --compare        # from local/

- **All** plausible patches are here, not only those that fail L1 or L2, so the share of incorrect patches can be compared with the
  one on our tasks.
- `qwen_verified_64k_corrected` is the Qwen run with 9 tasks repeated without network.
- `luna_verified_medium` was added on 14 December: 10 patches, 4 of them identical to a patch inspected before. Their sheets say so at the
  top: copy your own earlier row. The other 6 are new. Do not change the rows of the other runs.
- L1 comes from PatchDiff (`-o`) and is missing for some patches. Judge them in the same way. Do not look at PatchDiff's L2 results
  before you have finished.
- These issues are older and well known. Judge from the issue and the code in the sheet, not from what you remember of the fix.
- Images are the official SWE-bench ones: `docker pull <image>` before `docker run` (not needed if you only read the sheets).
