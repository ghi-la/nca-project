#!/bin/bash
set -uxo pipefail
cd /testbed
git config --global --add safe.directory /testbed
git status
git -c core.fileMode=false diff c174222e84782ae566d9cb6314811eba0926b31d
git checkout c174222e84782ae566d9cb6314811eba0926b31d -- t/integration/test_canvas.py t/unit/tasks/test_canvas.py
git apply -v - <<'EOF_NCA_TEST_PATCH_7f3a'
diff --git a/t/integration/test_canvas.py b/t/integration/test_canvas.py
index 0ee2b35573d..5421ba18147 100644
--- a/t/integration/test_canvas.py
+++ b/t/integration/test_canvas.py
@@ -22,7 +22,8 @@
                     ids, mul, print_unicode, raise_error, redis_count, redis_echo, redis_echo_group_id,
                     replace_with_chain, replace_with_chain_which_contains_a_group, replace_with_chain_which_raises,
                     replace_with_empty_chain, replace_with_stamped_task, retry_once, return_exception,
-                    return_priority, second_order_replace1, tsum, write_to_file_and_return_int, xsum)
+                    return_priority, return_request_eta, second_order_replace1, tsum, write_to_file_and_return_int,
+                    xsum)
 
 TIMEOUT = 60
 
@@ -1821,6 +1822,25 @@ def test_chord_order(self, manager):
         result = c()
         assert result.get() == inputs
 
+    def test_group_or_task_countdown_delays_header(self, manager):
+        """countdown on group|task must delay header tasks (#7851)."""
+        try:
+            manager.app.backend.ensure_chords_allowed()
+        except NotImplementedError as e:
+            raise pytest.skip(e.args[0])
+
+        countdown = 2
+        started = monotonic()
+        result = (
+            group(return_request_eta.s(), return_request_eta.s())
+            | identity.s()
+        ).apply_async(countdown=countdown)
+        header_etas = result.get(timeout=TIMEOUT)
+        elapsed = monotonic() - started
+
+        assert elapsed >= countdown * 0.9
+        assert all(eta is not None for eta in header_etas)
+
     @pytest.mark.xfail(reason="async_results aren't performed in async way")
     def test_redis_subscribed_channels_leak(self, manager):
         if not manager.app.conf.result_backend.startswith('redis'):
diff --git a/t/unit/tasks/test_canvas.py b/t/unit/tasks/test_canvas.py
index a90bcbad07b..f32bb15b7bb 100644
--- a/t/unit/tasks/test_canvas.py
+++ b/t/unit/tasks/test_canvas.py
@@ -2007,6 +2007,55 @@ def test_clone_clones_body(self):
         z = y.clone()
         assert z.kwargs.get('body') is None
 
+    def _assert_header_received_delay(self, canvas, header_size, **delay):
+        with patch.object(
+            self.app.backend, "apply_chord",
+        ) as mock_apply_chord, patch(
+            "celery.canvas.Signature.apply_async",
+        ) as mock_apply_async:
+            canvas.apply_async(**delay)
+        assert mock_apply_async.call_count == header_size
+        for apply_call in mock_apply_async.call_args_list:
+            for key, value in delay.items():
+                assert apply_call.kwargs.get(key) == value
+        # chord.unlock retries keep their own default countdown
+        assert mock_apply_chord.call_args.kwargs.get("countdown") == 1
+
+    def test_group_or_task_apply_async_countdown_delays_header(self):
+        """countdown on group|task must delay the header, not only the body.
+
+        Regression for #7851: group | task is a chord, and apply_async(countdown=)
+        was bound to chord.run's unlock-retry argument, so the header ran
+        immediately and only the callback was delayed.
+        """
+        canvas = (
+            group(self.add.si(1, 2), self.add.si(3, 4), app=self.app)
+            | self.add.si(5, 6)
+            | self.add.si(7, 8)
+            | self.add.si(9, 10)
+        )
+        assert isinstance(canvas, chord)
+        self._assert_header_received_delay(canvas, 2, countdown=10)
+
+    def test_group_or_task_apply_async_eta_delays_header(self):
+        eta = sentinel.eta
+        canvas = group(self.add.si(1, 2), self.add.si(3, 4), app=self.app) | self.add.si(5, 6)
+        self._assert_header_received_delay(canvas, 2, eta=eta)
+
+    def test_group_or_task_set_countdown_delays_header(self):
+        canvas = group(self.add.si(1, 2), self.add.si(3, 4), app=self.app) | self.add.si(5, 6)
+        canvas.set(countdown=10)
+        with patch.object(
+            self.app.backend, "apply_chord",
+        ) as mock_apply_chord, patch(
+            "celery.canvas.Signature.apply_async",
+        ) as mock_apply_async:
+            canvas.apply_async()
+        assert mock_apply_async.call_count == 2
+        for apply_call in mock_apply_async.call_args_list:
+            assert apply_call.kwargs.get("countdown") == 10
+        assert mock_apply_chord.call_args.kwargs.get("countdown") == 1
+
     def test_argument_is_group(self):
         x = chord(group(self.add.s(2, 2), self.add.s(4, 4), app=self.app))
         assert x.tasks
EOF_NCA_TEST_PATCH_7f3a
: '>>>>> Start Test Output'
pytest -rA --color=no -p no:cacheprovider --continue-on-collection-errors t/unit/tasks/test_canvas.py
: '>>>>> End Test Output'
git checkout c174222e84782ae566d9cb6314811eba0926b31d -- t/integration/test_canvas.py t/unit/tasks/test_canvas.py
