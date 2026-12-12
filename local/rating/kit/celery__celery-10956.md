# celery__celery-10956

- repo: `celery/celery`, created: 2026-10-25, base_commit: `36596d094be3`
- PR: https://github.com/celery/celery/pull/10956
- issue: https://github.com/celery/celery/issues/4925
- FAIL_TO_PASS: 11 tests, PASS_TO_PASS: 41 tests, collection_error: **no**

## 1. Issue (what the agent sees)

Unstable group workflow feature. 
## Checklist
software -> celery:4.2.0 (windowlicker) kombu:4.2.1 py:3.6.3
            billiard:3.5.0.4 py-amqp:2.3.2
platform -> system:Linux arch:64bit imp:CPython
loader   -> celery.loaders.app.AppLoader
settings -> transport:amqp results:redis://127.0.0.1:6379/

BROKER_URL: 'amqp://guest:********@127.0.0.1:5672//'
CELERY_ACCEPT_CONTENT: ['json']
CELERY_RESULT_BACKEND: 'redis://127.0.0.1:6379/'
CELERY_RESULT_SERIALIZER: 'json'
CELERY_TASK_PROTOCOL: 2
CELERY_TASK_SERIALIZER: 'json'
os: <module 'os' from '/home/ehengao/miniconda3/envs/nia-dcs/lib/python3.6/os.py'>
CELERY_INCLUDE: ['nia_dcs.ccwp.tasks']

* [x] I have verified that the issue exists against the `master` branch of Celery.
yes

## Steps to reproduce
Run following test


```
def test_add_with_group():
    """test add task from the tutorial as a group
    """
    for i in range(100):
        print(f'Runnint test {i}')
        add1 = add.s(1, 2)
        add2 = add.s(3, 4)
        g = group(add1, add2)()
        print(f'GroupTasks:{g} sent!')
        r = g.get()
        print(r)
```

## Expected behavior
Task would pass every time. (randomly not always happen)

## Actual behavior
Task some time blocked and causing pytest in continues integration never returns. After doing some digging into the celery code. noticed that things randomly happen when the AsyncResult.**del** triggered somehow to delete RedisBacken._pending_result before the result is adding to the ResultConsumer.buckets causing the GroupResult still waiting for one of the task to finish.

## 2. Gold patch

```diff
diff --git a/celery/backends/asynchronous.py b/celery/backends/asynchronous.py
index 1f6507e4667..9f883a3111d 100644
--- a/celery/backends/asynchronous.py
+++ b/celery/backends/asynchronous.py
@@ -8,7 +8,7 @@
 from contextlib import contextmanager
 from queue import Empty
 from time import sleep
-from weakref import WeakKeyDictionary
+from weakref import WeakKeyDictionary, WeakValueDictionary
 
 from kombu.utils.compat import detect_environment
 
@@ -32,6 +32,17 @@
 )
 
 
+def _waiting_on(pending_results, task_id):
+    """Return every result object waiting on ``task_id``.
+
+    Several :class:`~celery.result.AsyncResult` objects can wait on the
+    same id, e.g. a group member and a poll of that member's id, so each
+    mapping holds the waiters for an id keyed by object identity.
+    """
+    return [result for mapping in pending_results
+            for result in list(mapping.get(task_id, {}).values())]
+
+
 class EventletAdaptedEvent:
     """
     An adapted eventlet event, designed to match the API of `threading.Event` and
@@ -272,10 +283,15 @@ def _maybe_resolve_from_buffer(self, result):
         result._maybe_set_cache(self._pending_messages.take(result.id))
 
     def _add_pending_result(self, task_id, result, weak=False):
+        # Every waiter is kept until its task is ready or forgotten (Issue
+        # #4925), so a get() that timed out keeps its result object alive
+        # until then: one object per call for a task that never finishes.
+        if any(r is result for r in _waiting_on(self._pending_results, task_id)):
+            return
         concrete, weak_ = self._pending_results
-        if task_id not in weak_ and result.id not in concrete:
-            (weak_ if weak else concrete)[task_id] = result
-            self.result_consumer.consume_from(task_id)
+        mapping, waiters = (weak_, WeakValueDictionary) if weak else (concrete, dict)
+        mapping.setdefault(task_id, waiters())[id(result)] = result
+        self.result_consumer.consume_from(task_id)
 
     def add_pending_results(self, results, weak=False):
         self.result_consumer.drainer.start()
@@ -283,13 +299,24 @@ def add_pending_results(self, results, weak=False):
                 for result in results]
 
     def remove_pending_result(self, result):
-        self._remove_pending_result(result.id)
-        self.on_result_fulfilled(result)
+        # Another result object may still be waiting on this id (Issue #4925),
+        # only stop consuming once the last one is gone.
+        if not self._remove_pending_result(result):
+            self.on_result_fulfilled(result)
         return result
 
-    def _remove_pending_result(self, task_id):
+    def _remove_pending_result(self, result):
+        """Stop tracking ``result``, return the results still waiting on its id."""
         for mapping in self._pending_results:
-            mapping.pop(task_id, None)
+            waiters = mapping.get(result.id)
+            if waiters is None:
+                continue
+            if waiters.get(id(result)) is result:
+                waiters.pop(id(result), None)
+            # also when the cycle collector already cleared a weak waiter
+            if not waiters:
+                mapping.pop(result.id, None)
+        return _waiting_on(self._pending_results, result.id)
 
     def on_result_fulfilled(self, result):
         self.result_consumer.cancel_for(result.id)
@@ -418,26 +445,17 @@ def on_wait_for_pending(self, result, timeout=None, **kwargs):
     def on_out_of_band_result(self, message):
         self.on_state_change(message.payload, message)
 
-    def _get_pending_result(self, task_id):
-        for mapping in self._pending_results:
-            try:
-                return mapping[task_id]
-            except KeyError:
-                pass
-        raise KeyError(task_id)
-
     def on_state_change(self, meta, message):
         if self.on_message:
             self.on_message(meta)
         if meta['status'] in states.READY_STATES:
             task_id = meta['task_id']
-            try:
-                result = self._get_pending_result(task_id)
-            except KeyError:
+            results = _waiting_on(self._pending_results, task_id)
+            if not results:
                 # send to buffer in case we received this result
                 # before it was added to _pending_results.
                 self._pending_messages.put(task_id, meta)
-            else:
+            for result in results:
                 result._maybe_set_cache(meta)
                 buckets = self.buckets
                 try:
diff --git a/celery/backends/base.py b/celery/backends/base.py
index f506c20af6d..15aafe865b1 100644
--- a/celery/backends/base.py
+++ b/celery/backends/base.py
@@ -12,7 +12,6 @@
 from datetime import timedelta
 from functools import partial
 from uuid import UUID
-from weakref import WeakValueDictionary
 
 from billiard.einfo import ExceptionInfo
 from kombu.compression import compress, decompress
@@ -271,7 +270,7 @@ def __init__(self, app,
         self.max_retries = conf.get('result_backend_max_retries', float("inf"))
         self.thread_safe = conf.get('result_backend_thread_safe', False)
 
-        self._pending_results = pending_results_t({}, WeakValueDictionary())
+        self._pending_results = pending_results_t({}, {})
         self._pending_messages = BufferMap(MESSAGE_BUFFER_MAX)
         self.url = url
```

## 3. Test patch

```diff
diff --git a/t/integration/test_canvas.py b/t/integration/test_canvas.py
index 62358fcc8cf..cd5fc3069fe 100644
--- a/t/integration/test_canvas.py
+++ b/t/integration/test_canvas.py
@@ -211,7 +211,6 @@ def test_complex_chain(self, manager):
         res = c()
         assert res.get(timeout=TIMEOUT) == [64, 65, 66, 67]
 
-    @pytest.mark.xfail(raises=TimeoutError, reason="Task is timeout")
     def test_group_results_in_chain(self, manager):
         # This adds in an explicit test for the special case added in commit
         # 1e3fcaa969de6ad32b52a3ed8e74281e5e5360e6
@@ -648,8 +647,7 @@ def test_chain_of_a_chord_and_three_tasks_and_a_group(self, manager):
         res = c()
         assert res.get(timeout=TIMEOUT) == [8, 8]
 
-    @pytest.mark.xfail(raises=TimeoutError, reason="Task is timeout")
-    def test_nested_chain_group_lone(self, manager):  # Fails with Redis 5.x
+    def test_nested_chain_group_lone(self, manager):
         """
         Test that a lone group in a chain completes.
         """
diff --git a/t/unit/backends/test_asynchronous.py b/t/unit/backends/test_asynchronous.py
index 3f2b9033f67..4e9b369fe41 100644
--- a/t/unit/backends/test_asynchronous.py
+++ b/t/unit/backends/test_asynchronous.py
@@ -1,17 +1,20 @@
+import gc
 import logging
 import os
 import socket
 import sys
 import threading
 import time
+from collections import deque
 from unittest.mock import Mock, patch
 
 import pytest
 from vine import promise
 
-from celery import chain, group
+from celery import chain, group, states
 from celery.backends.asynchronous import E_CELERY_RESTART_REQUIRED, BaseResultConsumer, greenletDrainer
 from celery.backends.base import Backend
+from celery.backends.redis import RedisBackend
 from celery.backends.rpc import RPCBackend
 from celery.utils import cached_property
 
@@ -746,3 +749,113 @@ def test_join_native_with_ready_nested_group(self, app, timeout):
 
         result.on_ready()
         assert result.join_native(timeout=timeout) == [101, [1001, 2001]]
+
+    @staticmethod
+    def _backend(app, backend_cls):
+        backend = backend_cls(app=app)
+        backend.result_consumer.consume_from = Mock(name='consume_from')
+        backend.result_consumer.cancel_for = Mock(name='cancel_for')
+        app._backend = backend
+        return backend
+
+    @staticmethod
+    def _success(task_id):
+        return {'task_id': task_id, 'status': states.SUCCESS, 'result': 42,
+                'traceback': None, 'children': None}
+
+    @pytest.mark.parametrize('backend_cls', [RedisBackend, RPCBackend])
+    def test_dropping_a_duplicate_keeps_the_pending_result(
+            self, app, backend_cls):
+        # Issue #4925: a throwaway AsyncResult for an id that is already
+        # pending, e.g. a progress poll of a group member, must not take the
+        # pending one with it when it is garbage collected.
+        backend = self._backend(app, backend_cls)
+        pending = app.AsyncResult('tid')
+        backend.add_pending_result(pending, weak=True)
+
+        duplicate = app.AsyncResult('tid')
+        del duplicate
+
+        backend.result_consumer.cancel_for.assert_not_called()
+        backend.result_consumer.on_state_change(self._success('tid'), None)
+        assert pending._cache['result'] == 42
+
+    @pytest.mark.parametrize('backend_cls', [RedisBackend, RPCBackend])
+    def test_every_waiter_for_an_id_is_resolved(self, app, backend_cls):
+        # Issue #4925: AsyncResult(id).get() while another AsyncResult for
+        # the same id is pending hung forever, the second one was never
+        # registered so nothing ever filled its cache.
+        backend = self._backend(app, backend_cls)
+        first, second = app.AsyncResult('tid'), app.AsyncResult('tid')
+        backend.add_pending_result(first)
+        backend.add_pending_result(second)
+
+        backend.result_consumer.on_state_change(self._success('tid'), None)
+
+        assert first._cache['result'] == 42
+        assert second._cache['result'] == 42
+
+    def test_weak_result_freed_by_the_cycle_collector_is_untracked(self, app):
+        # The cycle collector clears weak references before it calls
+        # __del__, so the result is already gone from its waiters when
+        # __del__ asks the backend to remove it.
+        backend = self._backend(app, RedisBackend)
+        result = app.AsyncResult('tid')
+        backend.add_pending_result(result, weak=True)
+        result.cycle = result
+        del result
+        gc.collect()
+
+        assert 'tid' not in backend._pending_results.weak
+        backend.result_consumer.cancel_for.assert_called_once_with('tid')
+
+    def test_subscription_cancelled_when_last_waiter_is_removed(self, app):
+        backend = self._backend(app, RedisBackend)
+        cancel_for = backend.result_consumer.cancel_for
+        first, second = app.AsyncResult('tid'), app.AsyncResult('tid')
+        backend.add_pending_result(first)
+        backend.add_pending_result(second)
+
+        backend.remove_pending_result(first)
+        cancel_for.assert_not_called()
+        backend.remove_pending_result(second)
+        cancel_for.assert_called_once_with('tid')
+
+    @pytest.mark.parametrize('first_weak,second_weak', [
+        (False, False), (True, True), (True, False), (False, True),
+    ])
+    def test_same_result_added_twice_is_tracked_once(
+            self, app, first_weak, second_weak):
+        # e.g. result.then() and then result.get() on the same object
+        backend = self._backend(app, RedisBackend)
+        result = app.AsyncResult('tid')
+
+        backend.add_pending_result(result, weak=first_weak)
+        backend.add_pending_result(result, weak=second_weak)
+
+        backend.result_consumer.consume_from.assert_called_once_with('tid')
+        assert sum(len(m.get('tid', {})) for m in backend._pending_results) == 1
+        backend.remove_pending_result(result)
+        assert not any(backend._pending_results)
+        backend.result_consumer.cancel_for.assert_called_once_with('tid')
+
+    @pytest.mark.parametrize('backend_cls', [RedisBackend, RPCBackend])
+    def test_native_join_gets_each_member_once_with_a_duplicate_waiter(
+            self, app, backend_cls):
+        # Issue #4925 at the iter_native level: a member is collected into
+        # the group's bucket exactly once, resolved, while another
+        # AsyncResult for its id is also waiting.
+        backend = self._backend(app, backend_cls)
+        member = app.AsyncResult('tid')
+        backend.add_pending_result(member, weak=True)
+        bucket = deque()
+        backend._collect_into(member, bucket)
+        duplicate = app.AsyncResult('tid')
+        backend.add_pending_result(duplicate)
+
+        backend.result_consumer.on_state_change(self._success('tid'), None)
+
+        assert [node.id for node in bucket] == ['tid']
+        assert bucket[0]._cache['result'] == 42
+        assert member._cache['result'] == 42
+        assert duplicate._cache['result'] == 42
```

## 4. FAIL_TO_PASS tests

- `t/unit/backends/test_asynchronous.py::test_AsyncBackendMixin::test_dropping_a_duplicate_keeps_the_pending_result[RPCBackend]`
- `t/unit/backends/test_asynchronous.py::test_AsyncBackendMixin::test_dropping_a_duplicate_keeps_the_pending_result[RedisBackend]`
- `t/unit/backends/test_asynchronous.py::test_AsyncBackendMixin::test_every_waiter_for_an_id_is_resolved[RPCBackend]`
- `t/unit/backends/test_asynchronous.py::test_AsyncBackendMixin::test_every_waiter_for_an_id_is_resolved[RedisBackend]`
- `t/unit/backends/test_asynchronous.py::test_AsyncBackendMixin::test_native_join_gets_each_member_once_with_a_duplicate_waiter[RPCBackend]`
- `t/unit/backends/test_asynchronous.py::test_AsyncBackendMixin::test_native_join_gets_each_member_once_with_a_duplicate_waiter[RedisBackend]`
- `t/unit/backends/test_asynchronous.py::test_AsyncBackendMixin::test_same_result_added_twice_is_tracked_once[False-False]`
- `t/unit/backends/test_asynchronous.py::test_AsyncBackendMixin::test_same_result_added_twice_is_tracked_once[False-True]`
- `t/unit/backends/test_asynchronous.py::test_AsyncBackendMixin::test_same_result_added_twice_is_tracked_once[True-False]`
- `t/unit/backends/test_asynchronous.py::test_AsyncBackendMixin::test_same_result_added_twice_is_tracked_once[True-True]`
- `t/unit/backends/test_asynchronous.py::test_AsyncBackendMixin::test_subscription_cancelled_when_last_waiter_is_removed`
