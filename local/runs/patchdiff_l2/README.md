PatchDiff L2 on the Verified sample.
Settings: -n 10 -r 2 -m 1, test generator Qwen3.8-27B served with vLLM (64k context),
src/llm.py changed as in local/patchdiff/llm_qwen_l2.patch (max_tokens 8192, timeout 1800 s, thinking off).
A run counts only if its log has no "Error in get_response".
django-12155: valid. pytest-8399: cut off at 02:35 by the end of the 4 h server job, in its last generation round; not counted.
