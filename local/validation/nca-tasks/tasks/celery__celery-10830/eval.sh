#!/bin/bash
set -uxo pipefail
cd /testbed
git config --global --add safe.directory /testbed
git status
git -c core.fileMode=false diff f8d52588ec347613ba20c044e63669cfe738b7a1
git checkout f8d52588ec347613ba20c044e63669cfe738b7a1 -- t/smoke/tests/test_memcached_backend.py t/unit/backends/test_base.py t/unit/backends/test_cache.py
git apply -v - <<'EOF_NCA_TEST_PATCH_7f3a'
diff --git a/t/integration/test_cache_backend.py b/t/integration/test_cache_backend.py
new file mode 100644
index 00000000000..706bffe72bf
--- /dev/null
+++ b/t/integration/test_cache_backend.py
@@ -0,0 +1,30 @@
+import time
+from types import SimpleNamespace
+
+import pytest
+
+from celery import states, uuid
+from celery.result import AsyncResult, GroupResult
+
+
+@pytest.mark.celery(result_expires=1, result_chord_expires=60)
+def test_chord_expires(app):
+    if not app.conf.result_backend.startswith('cache+memcached'):
+        pytest.skip('Requires memcached cache result backend.')
+
+    backend = app.backend
+    group_id, task_id = uuid(), uuid()
+    header = GroupResult(group_id, [AsyncResult(task_id), AsyncResult(uuid())])
+    request = SimpleNamespace(id=task_id, group=group_id, chord={})
+    try:
+        backend.apply_chord((group_id, header.results), None)
+        backend.store_result(task_id, 1, states.SUCCESS)
+        backend.on_chord_part_return(request, states.SUCCESS, 1)
+        time.sleep(2)
+
+        assert backend.get_task_meta(task_id, cache=False)['result'] == 1
+        assert GroupResult.restore(group_id, backend=backend) == header
+    finally:
+        backend.forget(task_id)
+        backend.delete_group(group_id)
+        backend.delete(backend.get_key_for_chord(group_id))
diff --git a/t/smoke/tests/test_memcached_backend.py b/t/smoke/tests/test_memcached_backend.py
index a3cdbac0493..7251f101581 100644
--- a/t/smoke/tests/test_memcached_backend.py
+++ b/t/smoke/tests/test_memcached_backend.py
@@ -10,9 +10,9 @@
 import pytest
 from pytest_celery import RESULT_TIMEOUT, CeleryBackendCluster, CeleryTestSetup, MemcachedTestBackend
 
-from celery import states
+from celery import Celery, states
 from celery.canvas import chord, group
-from t.integration.tasks import add, identity, tsum
+from t.integration.tasks import add, identity, sleeping, tsum
 
 # Larger than the default memcached item size limit (1 MB).
 TOO_LARGE_RESULT_SIZE = 2 * 1024 * 1024
@@ -45,3 +45,19 @@ def test_too_large_result_is_not_silently_dropped(self, celery_setup: CeleryTest
         with pytest.raises(Exception):
             res.get(timeout=RESULT_TIMEOUT)
         assert res.state == states.FAILURE
+
+
+class test_memcached_backend_chord_expires:
+    @pytest.fixture
+    def default_worker_app(self, default_worker_app: Celery) -> Celery:
+        app = default_worker_app
+        app.conf.result_expires = 2
+        app.conf.result_chord_expires = 60
+        return app
+
+    def test_chord_outlives_result_expires(self, celery_setup: CeleryTestSetup):
+        queue = celery_setup.worker.worker_queue
+        header = group(sleeping.si(4).set(queue=queue) for _ in range(3))
+        sig = chord(header, identity.s().set(queue=queue))
+        res = sig.apply_async(queue=queue)
+        assert res.get(timeout=RESULT_TIMEOUT) == [None, None, None]
diff --git a/t/unit/backends/test_base.py b/t/unit/backends/test_base.py
index 936ba24654b..8c2d0e89928 100644
--- a/t/unit/backends/test_base.py
+++ b/t/unit/backends/test_base.py
@@ -1757,6 +1757,7 @@ def callback(result):
             deps = GR.restore.return_value = Mock(name='DEPS')
             deps.__len__ = Mock()
             deps.__len__.return_value = 10
+            deps.results = []
             b.incr = Mock()
             b.incr.return_value = 10
             b.expire = Mock()
diff --git a/t/unit/backends/test_cache.py b/t/unit/backends/test_cache.py
index b85132ef553..3e3961046bb 100644
--- a/t/unit/backends/test_cache.py
+++ b/t/unit/backends/test_cache.py
@@ -1,7 +1,8 @@
 import sys
 import types
 from contextlib import contextmanager
-from unittest.mock import Mock, patch
+from datetime import timedelta
+from unittest.mock import Mock, call, patch
 
 import pytest
 from kombu.utils.encoding import bytes_to_str, ensure_bytes, str_to_bytes
@@ -85,6 +86,7 @@ def test_on_chord_part_return(self, restore):
         deps = Mock()
         deps.__len__ = Mock()
         deps.__len__.return_value = 2
+        deps.results = []
         restore.return_value = deps
         task = Mock()
         task.name = 'foobarbaz'
@@ -95,6 +97,7 @@ def test_on_chord_part_return(self, restore):
             uuid(),
             [self.app.AsyncResult(uuid()) for _ in range(3)],
         )
+        task.request.id = uuid()
         task.request.group = result_args[0]
         tb.apply_chord(result_args, None)
 
@@ -106,6 +109,74 @@ def test_on_chord_part_return(self, restore):
         deps.join_native.assert_called_with(propagate=True, timeout=3.0)
         deps.delete.assert_called_with()
 
+    @pytest.mark.parametrize(
+        'result_expires,chord_expires,expected_chord,expected_result', [
+            (100, 600, 600, 600),
+            (86400, 600, 600, 86400),
+            (100, None, 100, 100),
+            (100, 0, 0, 0),
+            (None, 600, 600, 0),
+        ])
+    @patch('celery.result.GroupResult.restore')
+    def test_chord_uses_chord_expires(self, restore, result_expires,
+                                      chord_expires, expected_chord,
+                                      expected_result):
+        self.app.conf.result_expires = result_expires
+        self.app.conf.result_chord_expires = chord_expires
+        tb = CacheBackend(backend='memory://', app=self.app)
+        restore.return_value.__len__ = Mock(return_value=2)
+        task = Mock()
+        task.request.id = uuid()
+        task.request.group = gid = uuid()
+        task.request.chord = {}
+        with patch.object(tb.client, 'set') as client_set, \
+                patch.object(tb, 'expire') as expire:
+            tb.apply_chord((gid, []), None)
+        client_set.assert_any_call(
+            tb.get_key_for_chord(gid), 0, expected_chord or 0)
+        expire.assert_called_once_with(
+            tb.get_key_for_group(gid), expected_result)
+        tb.client.set(tb.get_key_for_chord(gid), 0)
+        with patch.object(tb, 'expire') as expire:
+            tb.on_chord_part_return(task.request, states.SUCCESS, 1)
+        expire.assert_has_calls([
+            call(tb.get_key_for_chord(gid), expected_chord),
+            call(tb.get_key_for_group(gid), expected_result),
+            call(tb.get_key_for_task(task.request.id), expected_result),
+        ])
+
+    @patch('celery.result.GroupResult.restore')
+    def test_on_chord_part_return_resets_header_results(self, restore):
+        self.app.conf.result_expires = 100
+        self.app.conf.result_chord_expires = 0
+        tb = CacheBackend(backend='memory://', app=self.app)
+        task = Mock()
+        task.name = 'foobarbaz'
+        self.app.tasks['foobarbaz'] = task
+        task.request.id = uuid()
+        task.request.group = gid = uuid()
+        task.request.chord = signature(task)
+        header = [self.app.AsyncResult(uuid()) for _ in range(2)]
+        restore.return_value.__len__ = Mock(return_value=1)
+        restore.return_value.results = header
+        tb.client.set(tb.get_key_for_chord(gid), 0)
+        with patch.object(tb, 'expire') as expire:
+            tb.on_chord_part_return(task.request, states.SUCCESS, 1)
+        assert expire.call_args_list == [
+            call(tb.get_key_for_task(result.id), 100) for result in header]
+
+    def test_warns_on_chord_expires_over_30_days(self):
+        self.app.conf.result_chord_expires = timedelta(days=31)
+        with patch('celery.backends.cache.logger') as logger:
+            CacheBackend(backend='memory://', app=self.app)
+        logger.warning.assert_called_once()
+
+    def test_no_warning_on_chord_expires_within_30_days(self):
+        self.app.conf.result_chord_expires = timedelta(days=30)
+        with patch('celery.backends.cache.logger') as logger:
+            CacheBackend(backend='memory://', app=self.app)
+        logger.warning.assert_not_called()
+
     def test_mget(self):
         self.tb._set_with_state('foo', 1, states.SUCCESS)
         self.tb._set_with_state('bar', 2, states.SUCCESS)
@@ -497,6 +568,7 @@ def test_chord_with_pymemcache_signatures(self, restore):
 
                 deps = Mock()
                 deps.__len__ = Mock(return_value=2)
+                deps.results = []
                 restore.return_value = deps
                 task = Mock()
                 task.name = 'foobarbaz'
@@ -507,6 +579,7 @@ def test_chord_with_pymemcache_signatures(self, restore):
                     uuid(),
                     [self.app.AsyncResult(uuid()) for _ in range(2)],
                 )
+                task.request.id = uuid()
                 task.request.group = result_args[0]
                 b.apply_chord(result_args, None)
 
EOF_NCA_TEST_PATCH_7f3a
: '>>>>> Start Test Output'
pytest -rA --color=no -p no:cacheprovider --continue-on-collection-errors t/unit/backends/test_base.py t/unit/backends/test_cache.py
: '>>>>> End Test Output'
git checkout f8d52588ec347613ba20c044e63669cfe738b7a1 -- t/smoke/tests/test_memcached_backend.py t/unit/backends/test_base.py t/unit/backends/test_cache.py
