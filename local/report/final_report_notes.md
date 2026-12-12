# Notes for the final report

## Why the two raters disagreed on test validity (first round, 25 tasks)

Facts (from `rating/rating_matteo.csv`, `rating/rating_sasha.csv`, `rating/agreement_matteo_vs_sasha.md`):
- Test validity: weighted κ = 0.11, 52% agreement on the keep/drop boundary. Issue specification: weighted κ = 0.47, 76%.
- The disagreement on tests went one way only: in all 12 disputed tasks Matteo gave `tests_score` 1 and Sasha 2 or 3.
- Matteo used only scores 1 and 2 (14 and 11 tasks); Sasha gave 3 to 17 tasks.

Cause: the two raters answered different questions.
- Matteo judged **what the tests check**: whether they exercise the behaviour described in the issue.
- Sasha judged **whether another correct fix would fail them**, which is what the rubric asks
  ("Would the FAIL_TO_PASS tests accept every reasonable solution of the issue?").

A test can be on topic and still reject correct solutions. Examples:
- `psf__black-5386`: the issue proposes falling back to the current directory; the test rejects that fix.
- `scrapy__scrapy-8224`: 5 of the 6 FAIL_TO_PASS tests need names the issue never gives (e.g. the meta key `skip_dupefilter_once`).
- `celery__celery-10606`: 5 of the 8 FAIL_TO_PASS tests check a schema migration or fallback the issue never mentions.

Resolution (12 December 2026): both authors adopted Sasha's reading. Sasha's scores are the agreed labels
(`rating/rating_consensus.csv`), and all 12 disputed tasks are dropped: **2 of 25 kept (8%), 23 dropped**
(`rating/selection_final.csv`). The original ratings are unchanged, and κ is always computed on them.

Draft paragraph:

> Agreement on test validity was low (weighted κ = 0.11) because the two raters read the question differently.
> One judged whether the tests exercise the behaviour described in the issue; the other, as the rubric asks,
> whether a different correct solution would also pass them. The difference was systematic: in all 12 disputed
> tasks the first rater scored the tests 1 and the second 2 or 3. We adopted the second reading, made it explicit
> in the rubric (rules T1-T4) and rated the new tasks independently with it. Under this reading only 2 of the
> first 25 tasks (8%) are kept.

To state under threats to validity:
- The 25 agreed labels are one rater's scores adopted by both, not a new independent rating. They must not be used to show improved agreement; only κ on the new tasks can.
- Claude drafted rules v2, and Matteo read Claude's analysis of the 12 disputed tasks before the agreement was recorded. The analysis sided with Sasha on keep/drop in all 12.
