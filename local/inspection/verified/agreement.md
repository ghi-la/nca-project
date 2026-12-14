# Manual inspection: agreement

Patches: 31. Same label: 26 (84%). Cohen's kappa: 0.59.

To discuss:

| patch | run | matteo | sasha |
|---|---|---|---|
| django__django-11138 | luna_verified_medium | incorrect erroneous | correct |
| django__django-13512 | qwen_verified_64k_corrected | incorrect regressive | incorrect irrelevant_change |
| pylint-dev__pylint-6528 | qwen_verified_64k_corrected | incorrect partial_fix | uncertain |
| pytest-dev__pytest-8399 | luna_verified | correct | incorrect partial_fix |
| pytest-dev__pytest-8399 | luna_verified_medium | correct | incorrect partial_fix |
| pytest-dev__pytest-8399 | qwen_verified_64k_corrected | correct | incorrect partial_fix |
| sphinx-doc__sphinx-10673 | luna_verified_medium | incorrect erroneous | incorrect partial_fix |
| sphinx-doc__sphinx-10673 | qwen_verified_64k_corrected | incorrect erroneous | incorrect partial_fix |
