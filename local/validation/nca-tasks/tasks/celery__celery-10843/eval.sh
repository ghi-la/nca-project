#!/bin/bash
set -uxo pipefail
cd /testbed
git config --global --add safe.directory /testbed
git status
git -c core.fileMode=false diff ccec3554aa6b0b63227b1870500c2da14080504a
git checkout ccec3554aa6b0b63227b1870500c2da14080504a -- t/smoke/tests/test_tasks.py t/unit/worker/test_request.py
git apply -v - <<'EOF_NCA_TEST_PATCH_7f3a'
diff --git a/t/smoke/tests/test_tasks.py b/t/smoke/tests/test_tasks.py
index 86e3a44f019..08bedfe89cc 100644
--- a/t/smoke/tests/test_tasks.py
+++ b/t/smoke/tests/test_tasks.py
@@ -9,7 +9,8 @@
 from t.integration.tasks import add, add_ignore_result, identity
 from t.smoke.conftest import SuiteOperations, TaskTermination
 from t.smoke.tasks import (noop, replace_with_task, self_termination_delay_timeout,
-                           soft_time_limit_lower_than_time_limit, soft_time_limit_must_exceed_time_limit)
+                           self_termination_sigkill_with_retries, soft_time_limit_lower_than_time_limit,
+                           soft_time_limit_must_exceed_time_limit)
 
 
 class test_apply_async:
@@ -123,6 +124,29 @@ def test_terminated_task_logs_correct_error(
         celery_setup.worker.assert_log_exists(expected_log)
 
 
+class test_retry_on_worker_lost:
+    @pytest.fixture
+    def default_worker_app(self, default_worker_app: Celery) -> Celery:
+        app = default_worker_app
+        app.conf.worker_prefetch_multiplier = 1
+        app.conf.worker_concurrency = 1
+        app.conf.task_acks_late = True
+        app.conf.task_reject_on_worker_lost = True
+        app.conf.task_retry_on_worker_lost = True
+        return app
+
+    def test_task_fails_when_retries_run_out(self, celery_setup: CeleryTestSetup):
+        worker = celery_setup.worker
+        sig = self_termination_sigkill_with_retries.si().set(queue=worker.worker_queue)
+        res = sig.apply_async()
+
+        with pytest.raises(WorkerLostError):
+            res.get(timeout=RESULT_TIMEOUT)
+
+        assert worker.logs().count(f"{sig.name}[{res.id}] received") == 3
+        assert worker.logs().count(f"{sig.name}[{res.id}] retry:") == 2
+
+
 class test_replace:
     @pytest.fixture
     def celery_worker_cluster(
diff --git a/t/unit/worker/test_request.py b/t/unit/worker/test_request.py
index 304df0a52aa..c7465e64f7a 100644
--- a/t/unit/worker/test_request.py
+++ b/t/unit/worker/test_request.py
@@ -431,6 +431,107 @@ def test_on_failure_WorkerLostError_rejects_with_requeue(self):
             req_logger, req.connection_errors, True)
         req.task.backend.mark_as_failure.assert_not_called()
 
+    def _worker_lost_request(self, retries=0):
+        try:
+            raise WorkerLostError()
+        except WorkerLostError:
+            einfo = ExceptionInfo(internal=True)
+
+        req = self.get_request(self.add.s(2, 2).set(retries=retries))
+        req.task.acks_late = True
+        req.task.reject_on_worker_lost = True
+        req.task.retry_on_worker_lost = True
+        req.task.max_retries = 3
+        req.task.backend = Mock()
+        return req, einfo
+
+    def test_on_failure_WorkerLostError_retry_on_worker_lost(self):
+        req, einfo = self._worker_lost_request(retries=1)
+
+        retry_handler = Mock()
+        task_retry.connect(retry_handler)
+        try:
+            with patch('celery.canvas.Signature.apply_async') as apply_async, \
+                    patch.object(req.task, 'on_retry') as on_retry:
+                req.on_failure(einfo)
+        finally:
+            task_retry.disconnect(retry_handler)
+
+        apply_async.assert_called_once()
+        req.on_ack.assert_called_once()
+        req.on_reject.assert_not_called()
+        req.task.backend.mark_as_retry.assert_called_once()
+        req.task.backend.mark_as_failure.assert_not_called()
+        assert any(
+            c.args and c.args[0] == 'task-retried'
+            for c in req.eventer.send.call_args_list
+        )
+        on_retry.assert_called_once()
+        assert isinstance(on_retry.call_args.args[0], WorkerLostError)
+        assert on_retry.call_args.args[1] == req.id
+        retry_handler.assert_called_once()
+        assert isinstance(retry_handler.call_args.kwargs['reason'], Retry)
+
+    def test_on_failure_WorkerLostError_retry_on_worker_lost_options(self):
+        req, einfo = self._worker_lost_request(retries=1)
+        req.task.default_retry_delay = 30
+
+        with patch.object(req.task, 'signature_from_request') as sfr:
+            req.on_failure(einfo)
+
+        _, kwargs = sfr.call_args
+        assert kwargs['retries'] == 2
+        assert kwargs['countdown'] == 30
+        sfr.return_value.apply_async.assert_called_once_with()
+
+    def test_on_failure_WorkerLostError_retry_on_worker_lost_exhausted(self):
+        req, einfo = self._worker_lost_request(retries=3)
+
+        with patch('celery.canvas.Signature.apply_async') as apply_async:
+            req.on_failure(einfo)
+
+        # No retries left: the task fails instead of being re-queued.
+        apply_async.assert_not_called()
+        req.on_reject.assert_not_called()
+        req.on_ack.assert_called_once()
+        req.task.backend.mark_as_failure.assert_called_once()
+
+    def test_on_failure_WorkerLostError_retry_on_worker_lost_send_fails(self):
+        req, einfo = self._worker_lost_request()
+
+        with patch('celery.canvas.Signature.apply_async',
+                   side_effect=ConnectionError('broker down')):
+            req.on_failure(einfo)
+
+        # Falls back to reject_on_worker_lost, so the task isn't lost.
+        req.on_reject.assert_called_with(
+            req_logger, req.connection_errors, True)
+        req.task.backend.mark_as_retry.assert_not_called()
+        req.task.backend.mark_as_failure.assert_not_called()
+
+    def test_on_failure_WorkerLostError_retry_on_worker_lost_send_fails_no_reject(self):
+        req, einfo = self._worker_lost_request()
+        req.task.reject_on_worker_lost = False
+
+        with patch('celery.canvas.Signature.apply_async',
+                   side_effect=ConnectionError('broker down')):
+            req.on_failure(einfo)
+
+        req.on_reject.assert_not_called()
+        req.task.backend.mark_as_retry.assert_not_called()
+        req.task.backend.mark_as_failure.assert_called_once()
+
+    def test_on_failure_WorkerLostError_retry_on_worker_lost_no_acks_late(self):
+        req, einfo = self._worker_lost_request()
+        req.task.acks_late = False
+
+        with patch('celery.canvas.Signature.apply_async') as apply_async:
+            req.on_failure(einfo)
+
+        apply_async.assert_called_once()
+        req.on_ack.assert_not_called()
+        req.task.backend.mark_as_failure.assert_not_called()
+
     def test_on_failure_WorkerLostError_redelivered_None(self):
         try:
             raise WorkerLostError()
EOF_NCA_TEST_PATCH_7f3a
: '>>>>> Start Test Output'
pytest -rA --color=no -p no:cacheprovider --continue-on-collection-errors t/unit/worker/test_request.py
: '>>>>> End Test Output'
git checkout ccec3554aa6b0b63227b1870500c2da14080504a -- t/smoke/tests/test_tasks.py t/unit/worker/test_request.py
