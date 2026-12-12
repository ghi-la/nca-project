#!/bin/bash
set -uxo pipefail
cd /testbed
git config --global --add safe.directory /testbed
git status
git -c core.fileMode=false diff 55086180121b2078908be1fcfdfd1ddd80243ddb
git checkout 55086180121b2078908be1fcfdfd1ddd80243ddb -- t/smoke/tests/test_control.py t/unit/worker/test_consumer.py
git apply -v - <<'EOF_NCA_TEST_PATCH_7f3a'
diff --git a/t/smoke/tests/test_control.py b/t/smoke/tests/test_control.py
index 93533ccdb05..00831f7a77f 100644
--- a/t/smoke/tests/test_control.py
+++ b/t/smoke/tests/test_control.py
@@ -8,6 +8,8 @@
 from t.integration.tasks import add
 from t.smoke.tasks import long_running_task, summarize_results
 
+PENDING_OPERATIONS_QUEUE = "pending_operations_queue"
+
 
 class test_control:
     def test_sanity(self, celery_setup: CeleryTestSetup):
@@ -61,6 +63,55 @@ def test_report_with_multiserver_result_backend(self, celery_setup: CeleryTestSe
             app.conf.result_backend = orig_backend
 
 
+class test_pending_operation_order:
+    @pytest.fixture
+    def default_worker_command(self, default_worker_container_cls):
+        return default_worker_container_cls.command(
+            "--pool=gevent",
+            "--concurrency=1",
+        )
+
+    def test_add_then_cancel_consumer_preserves_order(
+        self,
+        celery_setup: CeleryTestSetup,
+    ):
+        app = celery_setup.app
+        worker = celery_setup.worker
+        destination = [worker.hostname()]
+
+        replies = app.control.broadcast(
+            "schedule_add_then_cancel_consumer",
+            arguments={"queue": PENDING_OPERATIONS_QUEUE},
+            destination=destination,
+            reply=True,
+            timeout=RESULT_TIMEOUT,
+        )
+        assert replies == [
+            {worker.hostname(): {"scheduled": PENDING_OPERATIONS_QUEUE}}
+        ]
+
+        @retry(stop=stop_after_attempt(20), wait=wait_fixed(0.5), reraise=True)
+        def wait_until_pending_operations_are_drained() -> None:
+            replies = app.control.broadcast(
+                "pending_operations_count",
+                destination=destination,
+                reply=True,
+                timeout=RESULT_TIMEOUT,
+            )
+            assert replies == [{worker.hostname(): 0}]
+
+        wait_until_pending_operations_are_drained()
+
+        active_queues = app.control.inspect(
+            destination=destination,
+            timeout=RESULT_TIMEOUT,
+        ).active_queues()
+        assert active_queues is not None
+        assert PENDING_OPERATIONS_QUEUE not in {
+            queue["name"] for queue in active_queues[worker.hostname()]
+        }
+
+
 class test_revoke_chord_member:
     @pytest.fixture
     def default_worker_app(self, default_worker_app: Celery) -> Celery:
diff --git a/t/unit/worker/test_consumer.py b/t/unit/worker/test_consumer.py
index d4ef0f7713f..7aec01c8e63 100644
--- a/t/unit/worker/test_consumer.py
+++ b/t/unit/worker/test_consumer.py
@@ -1311,7 +1311,7 @@ def test_perform_pending_operations_all_success(self):
         mock_operation_2 = Mock()
 
         # Add mock operations to _pending_operations
-        c._pending_operations = [mock_operation_1, mock_operation_2]
+        c._pending_operations = deque([mock_operation_1, mock_operation_2])
 
         # Call perform_pending_operations
         c.perform_pending_operations()
@@ -1323,6 +1323,18 @@ def test_perform_pending_operations_all_success(self):
         # Ensure all pending operations are cleared
         assert len(c._pending_operations) == 0
 
+    def test_perform_pending_operations_in_scheduling_order(self):
+        c = self.get_consumer(no_hub=True)
+        operations = []
+
+        c.call_soon(operations.append, 'first')
+        c.call_soon(operations.append, 'second')
+
+        c.perform_pending_operations()
+
+        assert operations == ['first', 'second']
+        assert len(c._pending_operations) == 0
+
     def test_perform_pending_operations_with_exception(self):
         """
         Test that pending operations are processed even if one raises an exception, and
@@ -1335,7 +1347,7 @@ def test_perform_pending_operations_with_exception(self):
         mock_operation_success = Mock()
 
         # Add operations to _pending_operations
-        c._pending_operations = [mock_operation_fail, mock_operation_success]
+        c._pending_operations = deque([mock_operation_fail, mock_operation_success])
 
         # Patch logger to avoid logging during the test
         with patch('celery.worker.consumer.consumer.logger.exception') as mock_logger:
@@ -1402,7 +1414,7 @@ def test_call_soon_ack_logs_callback_exception(self):
     def test_call_soon_ack_does_not_append_to_pending_ops(self):
         """Ack/reject callbacks must not be deferred to _pending_operations."""
         c = self.get_consumer(no_hub=True)
-        c._pending_operations = []
+        c._pending_operations = deque()
         callback = Mock()
 
         c.call_soon_ack(callback)
EOF_NCA_TEST_PATCH_7f3a
: '>>>>> Start Test Output'
pytest -rA --color=no -p no:cacheprovider --continue-on-collection-errors t/unit/worker/test_consumer.py
: '>>>>> End Test Output'
git checkout 55086180121b2078908be1fcfdfd1ddd80243ddb -- t/smoke/tests/test_control.py t/unit/worker/test_consumer.py
