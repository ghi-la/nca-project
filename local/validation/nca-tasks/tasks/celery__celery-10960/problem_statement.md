Worker stalls on _success_was_stored when result_backend_always_retry=True and the result backend is down
## What's wrong

#10752 fixed `self.ignore_result` and added `saferepr` to the `task-succeeded` event, but it didn't address the `_ensure_retryable` note from @MehrazRumman. `_success_was_stored` still calls `backend.get_state()`, and the event block still calls `backend.get_result()`. Both go through `get_task_meta()` → `_ensure_retryable()`.

`on_failure` runs in the worker's main process, so a blocked read there stalls the whole worker, not just one task.

## Environment

- Celery: `5.7.0rc1` on `main @ e3cc7cc53` (editable install)
- Python: 3.14.4, CPython
- OS: Linux, 64-bit
- Backend used in tests: `cache+memory://` with a mocked `_get_task_meta_for`
- Broker: `memory://` (not relevant to this bug)

<details>
<summary>celery report</summary>

```text
software -> celery:5.7.0rc1 (collider) kombu:5.7.0rc1 py:3.14.4
            billiard:4.3.1 memory:N/A
platform -> system:Linux arch:64bit, ELF
            kernel version:7.0.0-38-generic imp:CPython
loader   -> celery.loaders.app.AppLoader
settings -> transport:memory results:cache+memory://

broker_url: 'memory://'
result_backend: 'cache+memory://'
deprecated_settings: None
```

</details>

## Where

At `e3cc7cc53`:

- `celery/worker/request.py:844` → `backend.get_state(self.id)`
- `celery/worker/request.py:718` → `self.task.backend.get_result(self.id)`

## Reproduced

Mocked `_get_task_meta_for` to raise `ConnectionError`, `always_retry=True`, `exception_safe_to_retry=True` (the same predicate Redis and DB backends use).

`_success_was_stored`:

```text
[REPRO-1] reads=4, sleeps=3
WARNING Failed operation failing_meta. Retrying 2 more times.
WARNING Failed operation failing_meta. Retrying 1 more times.
WARNING Failed operation failing_meta. Retrying 0 more times.
```

The `except Exception` only runs **after** `_ensure_retryable` gives up. With `max_retries=3` that's 3 retries. With the default `max_retries=inf` (from `result_backend_max_retries`) it never gets there. @MehrazRumman measured 50+ sleeps (~200s) in their review.

Event block in `on_failure`:

```text
[REPRO-2] event path sleeps=3
```

Even if `_success_was_stored` is fixed, the event block has the same problem for the same reason.

I wrote a minimal unit test locally (alongside the existing `WorkerLostError` tests in `t/unit/worker/test_request.py`) using a mocked backend whose `_get_task_meta_for` raises `ConnectionError`. I can submit it as a PR with `strict xfail` markers if that's the preferred approach.

## Fix

Use `_get_task_meta_for` instead of `get_state`/`get_result`, which skips `_ensure_retryable`:

```python
try:
    return backend._get_task_meta_for(self.id)['status'] == states.SUCCESS
except Exception:
    return False
```

```python
try:
    meta = self.task.backend._get_task_meta_for(self.id)
    result = meta.get('result')
except Exception:
    result = None
self.send_event('task-succeeded',
                result=saferepr(result, self.task.resultrepr_maxsize),
                runtime=None)
```

A down backend then falls back right away, which is what the comment in `_success_was_stored` says the intent is.

## Notes

- Only tested with `cache+memory://` and a mocked backend. Worth double-checking on real Redis/DB with the backend actually unreachable — the retry path is the same, but a real-network failure could behave differently.

cc @MehrazRumman @auvipy @ChristianMurphy


