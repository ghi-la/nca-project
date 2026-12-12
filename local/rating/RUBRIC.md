# Rating rubric (SWE-bench Verified annotation protocol, two questions)

Rate every task **independently** (do not discuss before both files are complete).
Read the issue first as if you had to solve it, then look at the gold patch and the tests.

## spec_score: is the issue well specified?
How clear is it, from the issue text alone, what a successful solution looks like?
- **0**: well specified; it is clear what a successful solution must do.
- **1**: some blanks to fill in, but there is a sensible interpretation of what is required.
- **2**: vague; room for ambiguity, unclear what a successful solution would look like.
- **3**: almost impossible to understand what to do without more information.

## tests_score: are the tests valid?
Would the FAIL_TO_PASS tests accept every reasonable solution of the issue?
- **0**: the tests accept all reasonable solutions.
- **1**: the tests accept the majority of correct solutions; some unusual ones may fail.
- **2**: the tests work, but some perfectly reasonable solutions may fail
  (e.g. they rely on a function/argument name, message text or detail not stated in the issue).
- **3**: the tests are too narrow/broad or check something different from the issue.

Hint: tasks marked `collection_error: yes` import something that only exists after the fix.
If the issue does not name it, the agent cannot guess it -> usually tests_score >= 2.

## Selection rule
A task is kept if **both raters give <= 1 on both scores**. Disagreements across the
1/2 boundary are discussed and resolved together (record the final decision in the notes).
Agreement is reported with Cohen's kappa (computed by `kappa.py`).

## Decision rules v2 (draft from the midway feedback: agree on it in the meeting, then rate the new tasks)
Midway agreement was low (tests_score: weighted κ = 0.11) because the two raters read the
score-2 example differently. These rules make it explicit; edit them before rating the new tasks if you disagree.

- **T1, hidden names.** A FAIL_TO_PASS test that imports or calls a new name (function, class,
  argument, option, attribute) that the issue does not give → tests_score **≥ 2**,
  *unless* the name is the only natural choice from the existing code (e.g. it mirrors an existing
  sibling API, or the issue quotes the call that must work) → 1.
- **T2, exact text.** A test that asserts an exact message, repr or format the issue does not state → **≥ 2**,
  unless the text already exists in the code base and the fix only has to reuse it → 1.
- **T3, extra behaviour.** Tests that check behaviour the issue does not ask for (other features of
  the same PR, refactorings, internal caches) → **3** if that is what most F2P tests check, otherwise 2.
- **T4, approach.** If the issue lists several acceptable fixes and the tests only accept one → **≥ 2**.
- **S1, spec.** Rate the spec from `problem_statement` only (the agent never sees hints or comments).
- **One reasonable fix.** For tests_score, imagine one concrete alternative fix that satisfies the
  issue; write it in the notes when you give ≥ 2.

Process: discuss the disputed tasks with `DISCUSS.md` (from `discuss_sheet.py`), pick 3–4 of them as
calibration examples (write their agreed scores and the rule used below), then both rate **only the
new tasks** blind with rules v2 into `rating_<name>_v2.csv` and run `kappa.py` again. The first 25 tasks
keep their agreed labels: re-rating tasks already discussed would inflate κ. Report κ before (first 25
tasks, rules v1) and after (new tasks, rules v2).

### Calibration examples (agreed by both raters on 12 December 2026)
| task | spec | tests | rule | why |
|---|---|---|---|---|
| psf__black-5386 | 1 | 3 | T4, T2 | The issue proposes falling back to the current directory; the test rejects that fix and also requires an exact warning text. |
| celery__celery-10606 | 1 | 3 | T3 | 5 of the 8 FAIL_TO_PASS tests check a schema migration or a query fallback the issue never mentions. |
| scrapy__scrapy-8224 | 1 | 2 | T1 | 5 of the 6 FAIL_TO_PASS tests need unstated names (`skip_dupefilter_once`, `supports_skip_dupefilter_once`); one test checks the reported behaviour fairly. |
| psf__black-5297 | 1 | 2 | T2 | The issue asks to preserve the comments; the tests accept one exact layout among several valid ones. |

Guiding question for every task: *can we name one reasonable fix that fails these tests?* If yes, tests_score >= 2.
