Source: Zenodo 10.5281/zenodo.17074796 (PatchDiff_0908.7z, md5 ec317f442b40122e646e46bb09eb1350), files
results/RQ2_OpenHands_qwen100.json, RQ2_OpenHands_difftests.json (gpt-4o-mini), RQ34.csv, RQ1_OpenHands_runall.json.
"files_with_difftests" = generated test files with a non-empty `differential_tests` list (before flaky filtering).
Selection (13/12): divergence found by both of the paper's models, no USE_X86 image (we run on arm64), two repos.
Our reproduction uses Qwen3.8-27B via vLLM (gpt-4o-mini is not enabled in our OpenAI project).
