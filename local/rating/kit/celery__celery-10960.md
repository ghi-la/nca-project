# celery__celery-10960

- repo: `celery/celery`, created: 2026-10-25, base_commit: `d819916f5613`
- PR: https://github.com/celery/celery/pull/10960
- issue: https://github.com/celery/celery/issues/10957
- FAIL_TO_PASS: 5 tests, PASS_TO_PASS: 172 tests, collection_error: **no**

## 1. Issue (what the agent sees)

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

## 2. Gold patch

```diff
diff --git a/celery/backends/base.py b/celery/backends/base.py
index 15aafe865b1..b1b98a8ea54 100644
--- a/celery/backends/base.py
+++ b/celery/backends/base.py
@@ -824,19 +824,20 @@ def _get_result_meta(self, result,
     def _sleep(self, amount):
         time.sleep(amount)
 
-    def _ensure_retryable(self, func, *args, fallback_exc=None, fallback_msg=None, **kwargs):
+    def _ensure_retryable(self, func, *args, fallback_exc=None, fallback_msg=None, max_retries=None, **kwargs):
         """Helper to execute a function with the backend's retry policy."""
         retries = 0
+        limit = self.max_retries if max_retries is None else max_retries
         while True:
             try:
                 return func(*args, **kwargs)
             except Exception as exc:
                 if self.always_retry and self.exception_safe_to_retry(exc):
-                    if retries < self.max_retries:
+                    if retries < limit:
                         retries += 1
                         logger.warning(
                             'Failed operation %s. Retrying %s more times.',
-                            getattr(func, '__name__', repr(func)), self.max_retries - retries,
+                            getattr(func, '__name__', repr(func)), limit - retries,
                             exc_info=True)
                         try:
                             self.on_backend_retryable_error(exc)
diff --git a/celery/worker/request.py b/celery/worker/request.py
index 7e8d2a8fe32..d3afc52610f 100644
--- a/celery/worker/request.py
+++ b/celery/worker/request.py
@@ -18,8 +18,8 @@
 from celery.app.task import Context
 from celery.app.trace import fast_trace_task, task_has_custom, trace_task, trace_task_ret
 from celery.concurrency.base import BasePool
-from celery.exceptions import (Ignore, InvalidTaskError, Reject, Retry, TaskRevokedError, Terminated,
-                               TimeLimitExceeded, WorkerLostError)
+from celery.exceptions import (BackendGetMetaError, Ignore, InvalidTaskError, Reject, Retry, TaskRevokedError,
+                               Terminated, TimeLimitExceeded, WorkerLostError)
 from celery.platforms import signals as _signals
 from celery.utils.functional import maybe, maybe_list, noop
 from celery.utils.log import get_logger
@@ -707,7 +707,13 @@ def on_failure(self, exc_info, send_failed_event=True, return_ok=False):
             return self.on_retry(exc_info)
 
         is_worker_lost = isinstance(exc, WorkerLostError)
-        if is_worker_lost and self._success_was_stored():
+
+        # _success_was_stored() returns the meta dictionary if the task
+        # already stored SUCCESS, or False otherwise. This allows us to reuse
+        # the fetched metadata below without a second backend round-trip.
+        success_meta = self._success_was_stored() if is_worker_lost else False
+
+        if success_meta:
             # The pool child stored SUCCESS and was lost afterwards, e.g. in
             # on_success, a task_postrun receiver or process_cleanup.
             # Recording a failure here would fire the errbacks and count a
@@ -716,11 +722,12 @@ def on_failure(self, exc_info, send_failed_event=True, return_ok=False):
                  self.name, self.id, exc)
             if self.task.acks_late:
                 self.acknowledge()
+
             # Emit the success event so Flower/events.State do not stay STARTED.
-            try:
-                result = self.task.backend.get_result(self.id)
-            except Exception:  # pylint: disable=broad-except
-                result = None
+            # Reuse the metadata we just fetched instead of hitting the backend
+            # again from the worker's main process (which can be slow during
+            # an outage).
+            result = success_meta.get('result')
             self.send_event(
                 'task-succeeded',
                 result=saferepr(result, self.task.resultrepr_maxsize),
@@ -843,8 +850,32 @@ def _success_was_stored(self):
         as_uri = getattr(backend, 'as_uri', None)
         if callable(as_uri) and as_uri() == 'rpc://':
             return False
+
+        # Bounded retry: keep the retry for transient blips, but cap it at
+        # 3 attempts so a down backend can't block the worker's main process
+        # indefinitely. Respect a lower user-configured
+        # result_backend_max_retries via min(). Pass max_retries explicitly
+        # instead of mutating backend.max_retries, which is shared across
+        # threads when result_backend_thread_safe=True. The isinstance guard
+        # is only around the min() computation to tolerate Mock backends in
+        # tests (a non-numeric max_retries falls back to the 3-attempt cap).
+        configured_max_retries = backend.max_retries
+        if isinstance(configured_max_retries, (int, float)):
+            bounded_max_retries = min(configured_max_retries, 3)
+        else:
+            bounded_max_retries = 3
+
         try:
-            return backend.get_state(self.id) == states.SUCCESS
+            meta = backend._ensure_retryable(
+                backend._get_task_meta_for,
+                fallback_exc=BackendGetMetaError,
+                fallback_msg="failed to get meta",
+                task_id=self.id,
+                max_retries=bounded_max_retries,
+            )
+            if meta['status'] == states.SUCCESS:
+                return meta
+            return False
         except Exception:  # pylint: disable=broad-except
             # No backend, or it can't be reached: keep the failure handling.
             return False
diff --git a/t/smoke/tasks.py b/t/smoke/tasks.py
index c2f240c6131..ccceab02633 100644
--- a/t/smoke/tasks.py
+++ b/t/smoke/tasks.py
@@ -112,3 +112,12 @@ def self_termination_exhaust_memory():
     mem = []
     while True:
         mem.append(" " * 10**6)
+
+
+@shared_task
+def kill_child_process_once(marker="/tmp/kill_child_process_once"):
+    """Exit the pool child on the first delivery only, as if it were OOM killed."""
+    if not os.path.exists(marker):
+        open(marker, "w").close()
+        os._exit(1)
+    return "survived"
```

## 3. Test patch

```diff
diff --git a/t/integration/test_request_backend_down.py b/t/integration/test_request_backend_down.py
new file mode 100644
index 00000000000..be11ee79036
--- /dev/null
+++ b/t/integration/test_request_backend_down.py
@@ -0,0 +1,80 @@
+import time
+from unittest.mock import Mock
+
+import pytest
+from billiard.einfo import ExceptionInfo
+
+from celery import Celery
+from celery.exceptions import WorkerLostError
+from celery.worker.request import Request
+
+
+@pytest.fixture
+def failing_app():
+    # Point at a closed port so connection attempts fail immediately.
+    app = Celery(
+        broker='memory://',
+        backend='redis://localhost:1/0'  # Port 1 is almost always closed
+    )
+    app.conf.result_backend_always_retry = True
+    app.conf.result_backend_max_retries = float('inf')
+    app.conf.result_backend_base_sleep_between_retries_ms = 10
+    app.conf.result_backend_max_sleep_between_retries_ms = 10
+    return app
+
+
+@pytest.mark.timeout(30)
+def test_on_failure_returns_fast_with_unreachable_backend(failing_app):
+    """
+    Integration test: a real backend connection failure should not block
+    on_failure() indefinitely. With the bounded retry, it should fail fast
+    and requeue the task.
+    """
+    @failing_app.task(bind=True, acks_late=True, reject_on_worker_lost=True)
+    def dummy_task(self):
+        pass
+
+    try:
+        raise WorkerLostError("Worker exited prematurely")
+    except WorkerLostError:
+        einfo = ExceptionInfo(internal=True)
+
+    # Create a mock message object that mimics Kombu's Message
+    message = Mock()
+    message.headers = {'id': 'test-id', 'task': dummy_task.name}
+    message.body = b'[]'
+    message.content_type = 'application/json'
+    message.content_encoding = 'utf-8'
+    message.payload = ([], {}, {})
+    message.delivery_info = {}
+    message.properties = {}
+
+    # Construct a minimal Request. We hold a reference to on_reject
+    # to assert on it after the failure is processed.
+    on_reject_mock = Mock()
+    req = Request(
+        message=message,
+        app=failing_app,
+        task=dummy_task,
+        on_ack=Mock(),
+        on_reject=on_reject_mock,
+    )
+
+    start_time = time.monotonic()
+    req.on_failure(einfo, send_failed_event=False)
+    elapsed = time.monotonic() - start_time
+
+    # On main this hangs indefinitely (in _success_was_stored);
+    # here it should fail fast and requeue.
+    assert elapsed < 2.0, (
+        f"on_failure took {elapsed:.2f}s. It should fail fast "
+        f"instead of retrying indefinitely with max_retries=inf."
+    )
+
+    # Ensure the task was actually requeued, not silently dropped.
+    # The on_reject callback receives (logger, connection_errors, requeue).
+    on_reject_mock.assert_called_once()
+    assert on_reject_mock.call_args.args[2] is True, (
+        "The task should be requeued (requeue=True) when the worker is lost "
+        "and reject_on_worker_lost is enabled."
+    )
diff --git a/t/smoke/tests/test_worker.py b/t/smoke/tests/test_worker.py
index a988848b634..f935a21b79b 100644
--- a/t/smoke/tests/test_worker.py
+++ b/t/smoke/tests/test_worker.py
@@ -684,3 +684,35 @@ def test_apply_async_succeeds_with_missing_queue_creation_disabled(
         app.conf.task_queues = {"non_default_queue": {}}
         result = add.apply_async((1, 2), queue="non_default_queue")
         assert result.get(timeout=RESULT_TIMEOUT) == 3
+
+
+class test_unreachable_result_backend(SuiteOperations):
+    @pytest.fixture
+    def default_worker_env(self, default_worker_env: dict) -> dict:
+        # The worker takes its result backend from this variable, not from
+        # app.conf, so point it at a port with nothing listening.
+        return {**default_worker_env, "CELERY_RESULT_BACKEND": "redis://localhost:9999/0"}
+
+    @pytest.fixture
+    def default_worker_app(self, default_worker_app: Celery) -> Celery:
+        app = default_worker_app
+        app.conf.result_backend_always_retry = True
+        app.conf.result_backend_max_retries = 9999999
+        app.conf.result_backend_base_sleep_between_retries_ms = 10
+        app.conf.result_backend_max_sleep_between_retries_ms = 10
+        app.conf.task_acks_late = True
+        app.conf.task_reject_on_worker_lost = True
+        return app
+
+    def test_worker_survives_child_death_with_unreachable_backend(self, celery_setup: CeleryTestSetup):
+        from t.smoke.tasks import kill_child_process_once
+        queue = celery_setup.worker.worker_queue
+
+        kill_child_process_once.si().set(queue=queue).delay()
+        celery_setup.worker.assert_log_exists("Worker exited prematurely", timeout=RESULT_TIMEOUT)
+
+        # On main, the main process now retries the read without end, so it
+        # never receives another task. The worker can't store results, so
+        # check its log instead of a result.
+        alive = identity.si("alive").set(queue=queue).delay()
+        celery_setup.worker.assert_log_exists(f"{alive.id}] received", timeout=RESULT_TIMEOUT)
diff --git a/t/unit/worker/test_request.py b/t/unit/worker/test_request.py
index 092fdf1780c..6090249f646 100644
--- a/t/unit/worker/test_request.py
+++ b/t/unit/worker/test_request.py
@@ -1240,8 +1240,12 @@ def test_on_failure_WorkerLostError_after_success_was_stored_acks_late(self):
         req.task.acks_late = True
         req.task.reject_on_worker_lost = True
         req.task.backend = Mock()
-        req.task.backend.get_state.return_value = states.SUCCESS
-        req.task.backend.get_result.return_value = 42
+        req.task.backend._ensure_retryable.return_value = {
+            'status': states.SUCCESS, 'result': 42
+        }
+        req.task.backend._get_task_meta_for.return_value = {
+            'status': states.SUCCESS, 'result': 42
+        }
         req.task.backend.as_uri.return_value = 'redis://localhost'
 
         req.on_failure(einfo)
@@ -1269,8 +1273,15 @@ def test_on_failure_WorkerLostError_after_success_skips_retry_on_worker_lost(sel
         req.task.retry_on_worker_lost = True
         req.task.max_retries = 3
         req.task.backend = Mock()
-        req.task.backend.get_state.return_value = states.SUCCESS
-        req.task.backend.get_result.return_value = 7
+        # _success_was_stored calls backend._ensure_retryable(...) directly
+        # with max_retries=3 (no more get_task_meta), so mock that instead.
+        req.task.backend._ensure_retryable.return_value = {
+            'status': states.SUCCESS, 'result': 7
+        }
+        # The task-succeeded event block still reads _get_task_meta_for.
+        req.task.backend._get_task_meta_for.return_value = {
+            'status': states.SUCCESS, 'result': 7
+        }
         req.task.backend.as_uri.return_value = 'redis://localhost'
 
         with patch('celery.canvas.Signature.apply_async') as apply_async:
@@ -2160,6 +2171,171 @@ def test_group_index(self):
         job = self.xRequest(id=uuid(), group_index=group_index)
         assert job.group_index == group_index
 
+    # Tests for the blocking issue in PR #10752.
+    # These tests verify that `_success_was_stored` uses a bounded retry so
+    # that a down backend cannot block the worker's main process, and that
+    # the `task-succeeded` event block bypasses `_ensure_retryable` via
+    # `_get_task_meta_for`.
+    def _setup_blocking_backend(self, req):
+        """Configure req.task.backend to raise ConnectionError on every read.
+
+        Returns (read_calls, sleep_calls) so the test can assert on retries.
+        """
+        backend = req.task.backend
+        backend.always_retry = True
+        backend.max_retries = 3
+        backend.base_sleep_between_retries_ms = 50
+        backend.max_sleep_between_retries_ms = 50
+        backend.url = 'cache+memory://'
+        backend._cache.clear()
+
+        read_calls = []
+        sleep_calls = []
+
+        def failing_meta(task_id):
+            read_calls.append(task_id)
+            raise ConnectionError("backend down")
+
+        backend._get_task_meta_for = failing_meta
+        backend._sleep = lambda amount: sleep_calls.append(amount)
+        backend.exception_safe_to_retry = lambda exc: True
+        backend.on_backend_retryable_error = lambda exc: None
+        return read_calls, sleep_calls
+
+    def test_repro_10957_event_block_does_not_retry_on_backend_down(self):
+        """
+        The `task-succeeded` event block must not go through `_ensure_retryable`.
+        Expected: 0 retries.
+        """
+        req = self.get_request(self.add.s(2, 2))
+        req._ignore_result = False
+
+        backend = req.task.backend
+        backend.always_retry = True
+        backend.max_retries = 3
+        backend.base_sleep_between_retries_ms = 50
+        backend.max_sleep_between_retries_ms = 50
+        backend.url = 'cache+memory://'
+        backend._cache.clear()
+
+        sleep_calls = []
+
+        def failing_meta(task_id):
+            raise ConnectionError("backend down")
+
+        backend._get_task_meta_for = failing_meta
+        backend._sleep = lambda amount: sleep_calls.append(amount)
+        backend.exception_safe_to_retry = lambda exc: True
+        backend.on_backend_retryable_error = lambda exc: None
+
+        try:
+            raise WorkerLostError()
+        except WorkerLostError:
+            einfo = ExceptionInfo()
+
+        # Force `_success_was_stored` to return True so we enter the event block.
+        with patch.object(req, '_success_was_stored', return_value={'status': states.SUCCESS, 'result': '42'}):
+            req.on_failure(einfo, send_failed_event=False)
+
+        assert len(sleep_calls) == 0, (
+            f"Expected 0 retries in event block, got {len(sleep_calls)} sleeps."
+        )
+
+    def test_repro_10957_requeue_with_failing_backend(self):
+        """
+        With acks_late and reject_on_worker_lost, on_failure should requeue
+        the task without blocking on the backend write, using a bounded retry.
+        """
+        try:
+            raise WorkerLostError()
+        except WorkerLostError:
+            einfo = ExceptionInfo(internal=True)
+
+        req = self.get_request(self.add.s(2, 2))
+        req.task.acks_late = True
+        req.task.reject_on_worker_lost = True
+
+        backend = req.task.backend
+        backend.always_retry = True
+        backend.max_retries = float('inf')  # Default
+        backend.exception_safe_to_retry = lambda exc: True
+        backend.on_backend_retryable_error = lambda exc: None
+
+        backend._get_task_meta_for = Mock(side_effect=ConnectionError("backend down"))
+        backend._store_result = Mock(side_effect=ConnectionError("backend down"))
+
+        sleep_calls = [0]
+
+        def counting_sleep(amount):
+            sleep_calls[0] += 1
+            if sleep_calls[0] >= 10:
+                raise RuntimeError("Stop retrying!")
+
+        backend._sleep = counting_sleep
+
+        req.on_failure(einfo)
+
+        req.on_reject.assert_called_with(req_logger, req.connection_errors, True)
+        backend._store_result.assert_not_called()
+        # On main: reaches 10. On this branch: stops at 3.
+        assert sleep_calls[0] <= 3
+
+    def test_repro_10957_does_not_hang_on_inf_retries(self):
+        """
+        On main, _success_was_stored uses get_state() -> _ensure_retryable
+        with max_retries=inf, so it retries until _sleep raises (10 times).
+        On this branch, the retry is bounded to 3, so it returns False fast.
+        """
+        req = self.get_request(self.add.s(2, 2))
+        req._ignore_result = False
+
+        backend = req.task.backend
+        backend.always_retry = True
+        backend.max_retries = float('inf')
+        backend.exception_safe_to_retry = lambda exc: True
+        backend.on_backend_retryable_error = lambda exc: None
+
+        backend._get_task_meta_for = Mock(side_effect=ConnectionError("backend down"))
+
+        sleep_calls = [0]
+
+        def counting_sleep(amount):
+            sleep_calls[0] += 1
+            if sleep_calls[0] >= 10:
+                raise RuntimeError("Stop retrying!")
+
+        backend._sleep = counting_sleep
+
+        result = req._success_was_stored()
+        assert result is False
+        # On main: reaches 10 (RuntimeError). On this branch: stops at 3.
+        assert sleep_calls[0] <= 3
+
+    def test_success_was_stored_keeps_a_lower_max_retries(self):
+        req = self.get_request(self.add.s(2, 2))
+        backend = req.task.backend
+        backend.always_retry = True
+        backend.max_retries = 1
+        backend.exception_safe_to_retry = lambda exc: True
+        backend.on_backend_retryable_error = lambda exc: None
+        backend._get_task_meta_for = Mock(side_effect=ConnectionError("backend down"))
+        backend._sleep = Mock()
+
+        assert req._success_was_stored() is False
+        assert backend._sleep.call_count == 1
+
+    def test_on_failure_reads_the_backend_only_when_the_worker_is_lost(self):
+        req = self.get_request(self.add.s(2, 2))
+        req._success_was_stored = Mock(return_value=False)
+        try:
+            raise KeyError('boom')
+        except KeyError:
+            einfo = ExceptionInfo()
+
+        req.on_failure(einfo)
+
+        req._success_was_stored.assert_not_called()
+
 
 class test_create_request_class(RequestCase):
```

## 4. FAIL_TO_PASS tests

- `t/unit/worker/test_request.py::test_Request::test_on_failure_WorkerLostError_after_success_skips_retry_on_worker_lost`
- `t/unit/worker/test_request.py::test_Request::test_on_failure_WorkerLostError_after_success_was_stored_acks_late`
- `t/unit/worker/test_request.py::test_Request::test_repro_10957_does_not_hang_on_inf_retries`
- `t/unit/worker/test_request.py::test_Request::test_repro_10957_event_block_does_not_retry_on_backend_down`
- `t/unit/worker/test_request.py::test_Request::test_repro_10957_requeue_with_failing_backend`
