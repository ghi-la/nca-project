#!/bin/bash
set -uxo pipefail
cd /testbed
git config --global --add safe.directory /testbed
git status
git -c core.fileMode=false diff 155a8f720b01ebd7999b34e525c121b8f824ac73
git checkout 155a8f720b01ebd7999b34e525c121b8f824ac73 -- t/integration/test_canvas.py t/unit/backends/test_base.py
git apply -v - <<'EOF_NCA_TEST_PATCH_7f3a'
diff --git a/t/integration/test_canvas.py b/t/integration/test_canvas.py
index e97c03683fb..62cae8364a0 100644
--- a/t/integration/test_canvas.py
+++ b/t/integration/test_canvas.py
@@ -118,6 +118,22 @@ def compare_group_ids_in_redis(redis_key='redis-group-ids'):
 
 
 class test_link_error:
+    @pytest.mark.parametrize('make_errback', [
+        lambda: tasks.errback_old_style_with_args.s('stored'),
+        lambda: tasks.errback_old_style_with_args.s(label='stored'),
+        lambda: tasks.errback_new_style_with_args.s('stored'),
+    ], ids=['old-style-args', 'old-style-kwargs', 'new-style-args'])
+    def test_mutable_errback_with_stored_arguments(self, make_errback, manager):
+        if not manager.app.conf.result_backend.startswith('redis'):
+            raise pytest.skip('Requires redis result backend.')
+        fail_sig = fail.s()
+        fail_sig_id = fail_sig.freeze().id
+        get_redis_connection().delete(fail_sig_id)
+        fail_sig.link_error(make_errback())
+        with pytest.raises(ExpectedException):
+            fail_sig.delay().get(timeout=TIMEOUT)
+        await_redis_echo({'stored'}, redis_key=fail_sig_id)
+
     @flaky
     def test_link_error_eager(self):
         exception = ExpectedException("Task expected to fail", "test")
diff --git a/t/unit/backends/test_base.py b/t/unit/backends/test_base.py
index 4d2b1f37ef3..a752ff0384a 100644
--- a/t/unit/backends/test_base.py
+++ b/t/unit/backends/test_base.py
@@ -656,6 +656,72 @@ def test_mark_as_failure__errback(self):
         b.mark_as_failure('id', exc, request=request)
         assert self.errback.last_result == 5
 
+    @pytest.mark.parametrize('use_kwargs', [False, True])
+    @pytest.mark.parametrize('eager', [False, True])
+    def test_old_style_errback_with_partial_arguments(self, use_kwargs, eager):
+        calls = []
+
+        @self.app.task(shared=False)
+        def old_errback(task_id, foo, bar, baz):
+            calls.append((task_id, foo, bar, baz))
+
+        self.app.conf.task_always_eager = eager
+        errback = (old_errback.s(foo=1, bar=2, baz=3) if use_kwargs
+                   else old_errback.s(1, 2, 3))
+        request = Context(id='failed-id', root_id='root-id',
+                          errbacks=[errback], delivery_info={})
+        if eager:
+            self.b._call_task_errbacks(request, ValueError(), None)
+            assert calls == [('failed-id', 1, 2, 3)]
+        else:
+            with patch('celery.backends.base.group') as mock_group:
+                self.b._call_task_errbacks(request, ValueError(), None)
+            mock_group.assert_called_once_with([errback], app=self.app)
+            mock_group.return_value.apply_async.assert_called_once_with(
+                ('failed-id',), parent_id='failed-id', root_id='root-id')
+            assert calls == []
+
+    @pytest.mark.parametrize('args,kwargs', [
+        ((1, 2, 3), {}),
+        ((), {'nope': 1}),
+        ((1,), {'task_id': 2}),
+    ])
+    def test_invalid_partial_errback_does_not_halt_other_errbacks(self, args, kwargs):
+        calls = []
+
+        @self.app.task(shared=False)
+        def bad_errback(task_id, foo):
+            raise AssertionError('invalid errback must not execute')
+
+        @self.app.task(shared=False)
+        def other_errback(task_id):
+            calls.append(task_id)
+
+        self.b._store_result = Mock()
+        bad = bad_errback.s(*args, **kwargs)
+        other = other_errback.s()
+        request = Context(id='failed-id', root_id='root-id',
+                          errbacks=[bad, other], delivery_info={})
+        with patch('celery.backends.base.group') as mock_group:
+            self.b.mark_as_failure('failed-id', ValueError(), request=request)
+        # The original header is new-style: a bad call is logged in isolation.
+        mock_group.assert_called_once_with([other], app=self.app)
+        mock_group.return_value.apply_async.assert_called_once_with(
+            ('failed-id',), parent_id='failed-id', root_id='root-id')
+
+    def test_new_style_errback_with_partial_arguments(self):
+        calls = []
+
+        @self.app.task(shared=False)
+        def new_errback(request, exc, traceback, label):
+            calls.append((request, exc, traceback, label))
+
+        request = Context(id='failed-id', errbacks=[new_errback.s('label')],
+                          delivery_info={})
+        exc = ValueError('failed')
+        self.b._call_task_errbacks(request, exc, 'traceback')
+        assert calls == [(request, exc, 'traceback', 'label')]
+
     @patch('celery.backends.base.group')
     def test_class_based_task_can_be_used_as_error_callback(self, mock_group):
         b = BaseBackend(app=self.app)
EOF_NCA_TEST_PATCH_7f3a
: '>>>>> Start Test Output'
pytest -rA --color=no -p no:cacheprovider --continue-on-collection-errors t/unit/backends/test_base.py
: '>>>>> End Test Output'
git checkout 155a8f720b01ebd7999b34e525c121b8f824ac73 -- t/integration/test_canvas.py t/unit/backends/test_base.py
