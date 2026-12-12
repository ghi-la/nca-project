# Disputed tasks (12), from selection_matteo_vs_sasha.csv

Rule of thumb from RUBRIC.md (section 'Decision rules v2'): apply the rubric example literally;
a test that needs a name/message/signature the issue does not give is tests_score >= 2,
unless that name is the only natural choice given the existing code.

## PrefectHQ__fastmcp-6147
kit: [kit/PrefectHQ__fastmcp-6147.md](kit/PrefectHQ__fastmcp-6147.md) · collection_error: n/a

| rater | spec | tests | notes |
|---|---|---|---|
| matteo | 1 | 1 | Clear goal (free the memory), several valid ways to do it; tests check the lifetime/GC cases described. |
| sasha | 1 | 2 | Clear goal (dropped servers' tool functions must be collectable); three alternative fixes offered, so the approach is open. Tests parametrize over four caches, two of them (_wrap_body_errors, session_id_parameter_names) not named in the issue, and require release with no explicit call, so the issue's remove_tool or public forget(fn) options fail. Weak/on-callable caching of all four passes. |
| claude (LLM, reference only) | 1 | 2 | leak clearly described, fix left open; tests import new internals (session_id_parameter_names, _wrap_body_errors) and check bound-method/partial cache ownership |

Agreed: spec = 1 · tests = 2 · final = drop · reason: Sasha's rating adopted by both (12/12/2026), see Sasha's note above.

## PrefectHQ__fastmcp-6187
kit: [kit/PrefectHQ__fastmcp-6187.md](kit/PrefectHQ__fastmcp-6187.md) · collection_error: n/a

| rater | spec | tests | notes |
|---|---|---|---|
| matteo | 1 | 1 | Issue says: make the template readable or don't list it; tests check consistent handling of non-identifier names. |
| sasha | 1 | 3 | Issue accepts two outcomes: make the template readable or don't list it. Tests accept only 'readable', so the other outcome the issue allows fails behaviourally: 3 (too narrow). Readable solutions also need the exact sanitized keys (_top, x_y, _1id, a_) and expand_uri_template/forward_uri support, which alone would be a 2. |
| claude (LLM, reference only) | 1 | 3 | issue accepts 'readable or not listed'; tests require one specific sanitisation scheme (_top, x_y, _1id) and leading-digit handling |

Agreed: spec = 1 · tests = 3 · final = drop · reason: Sasha's rating adopted by both (12/12/2026), see Sasha's note above.

## celery__celery-10605
kit: [kit/celery__celery-10605.md](kit/celery__celery-10605.md) · collection_error: no

| rater | spec | tests | notes |
|---|---|---|---|
| matteo | 0 | 1 | Specific repro and backend; tests check stamps are persisted in the database backend. |
| sasha | 1 | 3 | Expected behaviour clear (meta['stamp'] present with db backend); storage design left open. Tests poke internals: a 'stamps' LargeBinary column holding an encoded {'stamped_headers','stamps'} dict written directly in tests, _query_task deferring a missing 'stamps' column, TaskExtended.to_dict tolerating errors. A different storage design fails most F2P tests. |
| claude (LLM, reference only) | 1 | 2 | stamps not stored by DB backend: clear goal; tests also require missing-column migration fallback and tolerant to_dict, not in issue |

Agreed: spec = 1 · tests = 3 · final = drop · reason: Sasha's rating adopted by both (12/12/2026), see Sasha's note above.

## celery__celery-10606
kit: [kit/celery__celery-10606.md](kit/celery__celery-10606.md) · collection_error: no

| rater | spec | tests | notes |
|---|---|---|---|
| matteo | 0 | 1 | Problem and expected result (store children) are explicit; tests cover migration and read/write. |
| sasha | 1 | 3 | Short but clear: store children in the db backend so AsyncResult.children works; schema migration not mentioned. Most F2P tests target an auto-migration the issue never asks for (SessionManager._migrate_missing_columns, patched session.inspect/logger, 'Failed to add missing column' text) and a private _query_task fallback. Only the round-trip tests are fair. |
| claude (LLM, reference only) | 0 | 2 | store children in DB models: clear; tests also require schema-migration helpers (migrate_missing_columns, fallback on OperationalError) |

Agreed: spec = 1 · tests = 3 · final = drop · reason: Sasha's rating adopted by both (12/12/2026), see Sasha's note above.

## psf__black-5297
kit: [kit/psf__black-5297.md](kit/psf__black-5297.md) · collection_error: n/a

| rater | spec | tests | notes |
|---|---|---|---|
| matteo | 0 | 1 | Specific repro and expected result; fixture targets the attribute chain from the issue. |
| sasha | 1 | 2 | Clear bug: Black crashes (AST mismatch) and should keep the type: ignore comments in place. The exact output is not specified; tests expect one shape (app # ...  /  .builder.highlighter # ...  /  .formatter_args[...]) in stable and unstable. Other valid fixes (one attribute per line, keeping the source layout) would fail. |
| claude (LLM, reference only) | 1 | 2 | bug clear (keep inline type comments, no INTERNAL ERROR); expected output is one specific layout among several valid ones |

Agreed: spec = 1 · tests = 2 · final = drop · reason: Sasha's rating adopted by both (12/12/2026), see Sasha's note above.

## psf__black-5304
kit: [kit/psf__black-5304.md](kit/psf__black-5304.md) · collection_error: n/a

| rater | spec | tests | notes |
|---|---|---|---|
| matteo | 0 | 1 | Explicit example and desired output; test checks the redundant parentheses are removed. |
| sasha | 1 | 3 | Desired style clear for the sole-argument call case. The golden file also requires removing double parens around generators in lists, dicts, tuples, standalone statements, before trailers, and keyword/star args, plus a specific comment case. A fix scoped to the issue fails the one F2P test. |
| claude (LLM, reference only) | 1 | 2 | desired style given; tests cover many edge cases with exact output (power trailers, sole-argument rule) |

Agreed: spec = 1 · tests = 3 · final = drop · reason: Sasha's rating adopted by both (12/12/2026), see Sasha's note above.

## psf__black-5386
kit: [kit/psf__black-5386.md](kit/psf__black-5386.md) · collection_error: n/a

| rater | spec | tests | notes |
|---|---|---|---|
| matteo | 0 | 1 | Crash, condition and expected fallback defined; tests cover no common root and formatting. |
| sasha | 1 | 3 | Problem is clear; the issue offers a cwd fallback (the embedded PR description) or a clear CLI error. Gold returns (None, None) and warns. The F2P test mocks find_project_root to return (None, None) and requires the exact text 'No project root could be identified' and --quiet/--config silencing. The cwd fallback described in the issue fails it. |
| claude (LLM, reference only) | 0 | 2 | crash and suggested cwd fallback clear; F2P test expects a different behaviour (no project root + warning) |

Agreed: spec = 1 · tests = 3 · final = drop · reason: Sasha's rating adopted by both (12/12/2026), see Sasha's note above.

## psf__black-5408
kit: [kit/psf__black-5408.md](kit/psf__black-5408.md) · collection_error: n/a

| rater | spec | tests | notes |
|---|---|---|---|
| matteo | 1 | 1 | Open between a status flag and a count, but the wanted outputs are clear; tests check CLI and GitHub output. |
| sasha | 1 | 3 | Request is about the GitHub Action exposing whether files changed; output names undefined beyond an is_formatted example. Tests check a different place: the black CLI itself writing to $GITHUB_OUTPUT (plus a Report.write_github_outputs method). Adding outputs in action.yml, which is what the issue asks for, fails behaviourally: 3. |
| claude (LLM, reference only) | 1 | 3 | request: return status/number of changed files; tests need Report.write_github_outputs and exact keys (is_formatted, change_count, same_count, failure_count) |

Agreed: spec = 1 · tests = 3 · final = drop · reason: Sasha's rating adopted by both (12/12/2026), see Sasha's note above.

## psf__black-5416
kit: [kit/psf__black-5416.md](kit/psf__black-5416.md) · collection_error: n/a

| rater | spec | tests | notes |
|---|---|---|---|
| matteo | 0 | 1 | Precise before/after example; formatting tests check exactly that. |
| sasha | 1 | 3 | Issue shows only the for-loop case; 'unpacking' scope is unclear. The golden file covers assignments, comprehensions, with, del and star targets, with uneven choices (comprehension 'for ((a), (b))' keeps (a, b), 'del ((a), (b))' becomes 'del (a, b)', 'with ... as ((a), (b))' keeps one pair). A reasonable implementation would differ somewhere. |
| claude (LLM, reference only) | 1 | 2 | clear style request with example; tests fix exact output on many unpacking edge cases under preview |

Agreed: spec = 1 · tests = 3 · final = drop · reason: Sasha's rating adopted by both (12/12/2026), see Sasha's note above.

## scrapy__scrapy-8193
kit: [kit/scrapy__scrapy-8193.md](kit/scrapy__scrapy-8193.md) · collection_error: n/a

| rater | spec | tests | notes |
|---|---|---|---|
| matteo | 1 | 1 | Disable/limit the cache is open to interpretation; MEDIA_CACHE_SIZE=0 satisfies it, tests also cover limits and per-pipeline settings. |
| sasha | 2 | 3 | Poorly worded request for a setting to disable the media download cache. Tests check broader semantics, an LRU bound with sizes 2/0/-1 and a per-pipeline prefixed variant, so a 'disable cache' switch fails behaviourally, not just on the name MEDIA_CACHE_SIZE: 3 (too broad). Borderline with 2, worth discussing. |
| claude (LLM, reference only) | 2 | 3 | vague request to disable the download cache; tests require a MEDIA_CACHE_SIZE setting with LRU semantics and per-pipeline prefixed names |

Agreed: spec = 2 · tests = 3 · final = drop · reason: Sasha's rating adopted by both (12/12/2026), see Sasha's note above.

## scrapy__scrapy-8204
kit: [kit/scrapy__scrapy-8204.md](kit/scrapy__scrapy-8204.md) · collection_error: n/a

| rater | spec | tests | notes |
|---|---|---|---|
| matteo | 1 | 1 | Goal (propagate the exit code) is clear, the mechanism isn't; tests cover error close and custom reasons. |
| sasha | 2 | 2 | One-line request ('a way to propagate an exit code from a Spider'); mechanism undefined. Tests check that mechanism through unstated names: CloseSpider(error=True), a finish_reason_error stat, an error kwarg on spider_closed (existing engine tests now expect it). The behaviour (mark crawl failed, nonzero exit) is what the issue asks. Rubric case 2. |
| claude (LLM, reference only) | 2 | 3 | one-line request for a way to propagate exit codes; tests require CloseSpider(error=True) and the finish_reason_error stat |

Agreed: spec = 2 · tests = 2 · final = drop · reason: Sasha's rating adopted by both (12/12/2026), see Sasha's note above.

## scrapy__scrapy-8224
kit: [kit/scrapy__scrapy-8224.md](kit/scrapy__scrapy-8224.md) · collection_error: n/a

| rater | spec | tests | notes |
|---|---|---|---|
| matteo | 1 | 1 | Symptom and retry/redirect scenario described; tests cover duplicates, retries and the legacy scheduler. |
| sasha | 1 | 2 | Bug and expected output are clear (redirects of retried requests must still be dupe-filtered). test_retry_redirect_dupefilter checks that behaviour fairly; the other 5 F2P tests depend on unstated names, meta['skip_dupefilter_once'] and a warning naming supports_skip_dupefilter_once. Rubric case 2. |
| claude (LLM, reference only) | 0 | 2 | clear reproduction; part of the tests check the internal meta key skip_dupefilter_once |

Agreed: spec = 1 · tests = 2 · final = drop · reason: Sasha's rating adopted by both (12/12/2026), see Sasha's note above.

