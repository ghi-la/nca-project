#!/bin/bash
set -uxo pipefail
cd /testbed
git config --global --add safe.directory /testbed
git status
git -c core.fileMode=false diff bff6c2f5390c3abda5bb02bdd1eabb99891f5970
git checkout bff6c2f5390c3abda5bb02bdd1eabb99891f5970 -- t/integration/test_tasks.py t/unit/tasks/test_tasks.py
git apply -v - <<'EOF_NCA_TEST_PATCH_7f3a'
diff --git a/t/integration/test_tasks.py b/t/integration/test_tasks.py
index 3196de6182b..9443ae81fed 100644
--- a/t/integration/test_tasks.py
+++ b/t/integration/test_tasks.py
@@ -19,7 +19,8 @@
 from .tasks import (AddParameterModel, ClassBasedAutoRetryTask, ExpectedException, add, add_ignore_result,
                     add_not_typed, add_pydantic, add_pydantic_string_annotations, fail, fail_unpickleable,
                     print_unicode, record_replaced_task_nesting, reject_then_succeed, reject_without_requeue, retry,
-                    retry_once, retry_once_headers, retry_once_priority, retry_unpickleable, return_properties,
+                    retry_once, retry_once_headers, retry_once_priority, retry_unpickleable,
+                    retry_with_args_after_kwargs, retry_with_kwargs_after_args, return_properties,
                     return_request_time_limits, second_order_replace1, sleeping,
                     soft_time_limit_must_exceed_time_limit, task_with_declared_time_limits)
 
@@ -491,6 +492,21 @@ def test_retry(self, manager):
         assert result.get() == 'bar'
         assert result.status == 'SUCCESS'
 
+    def test_retry_switches_from_kwargs_to_args(self, manager):
+        result = retry_with_args_after_kwargs.apply_async(
+            kwargs={'foo': 1, 'bar': 2, 'label': 'kept'},
+        )
+        assert result.get(timeout=TIMEOUT) == {
+            'foo': 2, 'bar': 3, 'label': 'kept',
+            'retries': 1, 'is_eager': False,
+        }
+
+    def test_retry_switches_from_args_to_kwargs(self, manager):
+        result = retry_with_kwargs_after_args.apply_async(args=(1, 2))
+        assert result.get(timeout=TIMEOUT) == {
+            'foo': 2, 'bar': 2, 'retries': 1, 'is_eager': False,
+        }
+
     def test_retry_with_unpickleable_exception(self, manager):
         """Test a task that retries with an unpickleable exception.
 
diff --git a/t/unit/tasks/test_tasks.py b/t/unit/tasks/test_tasks.py
index 923ee5dbbc7..07896b5596e 100644
--- a/t/unit/tasks/test_tasks.py
+++ b/t/unit/tasks/test_tasks.py
@@ -418,6 +418,186 @@ def test_retry_no_args(self):
         self.retry_task_noargs.apply(propagate=True).get()
         assert self.retry_task_noargs.iterations == 4
 
+    def test_retry_with_args_after_initial_kwargs(self):
+        @self.app.task(bind=True, shared=False)
+        def task(self_, foo, bar, label=None):
+            if not self_.request.retries:
+                raise self_.retry(args=(foo + 1, bar + 1), countdown=0)
+            return foo, bar, label
+
+        result = task.apply(kwargs={'foo': 1, 'bar': 2, 'label': 'kept'},
+                            propagate=True)
+        assert result.get() == (2, 3, 'kept')
+
+    def test_retry_with_kwargs_after_initial_args(self):
+        @self.app.task(bind=True, shared=False)
+        def task(self_, foo, bar):
+            if not self_.request.retries:
+                raise self_.retry(kwargs={'foo': foo + 1}, countdown=0)
+            return foo, bar
+
+        result = task.apply(args=(1, 2), propagate=True)
+        assert result.get() == (2, 2)
+
+    def test_retry_with_kwargs_overriding_last_positional(self):
+        @self.app.task(bind=True, shared=False)
+        def task(self_, foo, bar):
+            if not self_.request.retries:
+                raise self_.retry(kwargs={'bar': bar + 1}, countdown=0)
+            return foo, bar
+
+        result = task.apply(args=(1, 2), propagate=True)
+        assert result.get() == (1, 3)
+
+    def test_retry_preserves_non_conflicting_request_kwargs(self):
+        @self.app.task(bind=True, shared=False)
+        def task(self_, foo, bar=None):
+            if not self_.request.retries:
+                raise self_.retry(args=(foo + 1,), countdown=0)
+            return foo, bar
+
+        result = task.apply(args=(1,), kwargs={'bar': 2}, propagate=True)
+        assert result.get() == (2, 2)
+
+    def test_retry_keeps_explicit_args_and_kwargs(self):
+        @self.app.task(bind=True, shared=False)
+        def task(self_, foo, bar=None):
+            if not self_.request.retries:
+                raise self_.retry(args=(foo + 1,), kwargs={'bar': 3}, countdown=0)
+            return foo, bar
+
+        result = task.apply(kwargs={'foo': 1, 'bar': 2}, propagate=True)
+        assert result.get() == (2, 3)
+
+    def test_retry_with_kwargs_overriding_varargs(self):
+        @self.app.task(bind=True, shared=False)
+        def task(self_, foo, *rest):
+            if not self_.request.retries:
+                raise self_.retry(kwargs={'foo': foo + 1}, countdown=0)
+            return foo, rest
+
+        result = task.apply(args=(1, 2, 3), propagate=True)
+        assert result.get() == (2, (2, 3))
+
+    def test_retry_with_kwargs_overriding_multiple_varargs_parameters(self):
+        @self.app.task(bind=True, shared=False)
+        def task(self_, foo, bar, *rest):
+            if not self_.request.retries:
+                raise self_.retry(kwargs={'foo': foo + 1, 'bar': bar + 1},
+                                  countdown=0)
+            return foo, bar, rest
+
+        result = task.apply(args=(1, 2, 4, 5), propagate=True)
+        assert result.get() == (2, 3, (4, 5))
+
+    def test_retry_does_not_mutate_explicit_kwargs_with_varargs(self):
+        retry_kwargs = {'foo': 2}
+
+        @self.app.task(bind=True, shared=False)
+        def task(self_, foo, *rest):
+            if not self_.request.retries:
+                raise self_.retry(kwargs=retry_kwargs, countdown=0)
+            return foo, rest
+
+        result = task.apply(args=(1, 2, 3), propagate=True)
+        assert result.get() == (2, (2, 3))
+        assert retry_kwargs == {'foo': 2}
+
+    @pytest.mark.parametrize('retry_kwargs, expected', (
+        ({'foo': 10}, (10, 2, (3, 4))),
+        ({'bar': 20}, (1, 20, (3, 4))),
+    ))
+    def test_retry_with_kwargs_overriding_one_parameter_before_varargs(
+            self, retry_kwargs, expected):
+        @self.app.task(bind=True, shared=False)
+        def task(self_, foo, bar, *rest):
+            if not self_.request.retries:
+                raise self_.retry(kwargs=retry_kwargs, countdown=0)
+            return foo, bar, rest
+
+        original_kwargs = retry_kwargs.copy()
+        result = task.apply(args=(1, 2, 3, 4), propagate=True)
+        assert result.get() == expected
+        assert retry_kwargs == original_kwargs
+
+    def test_retry_keeps_positional_only_name_in_extra_kwargs(self):
+        @self.app.task(bind=True, shared=False)
+        def task(self_, foo, /, bar, **extra):
+            if not self_.request.retries:
+                raise self_.retry(kwargs={'foo': 10, 'bar': 20}, countdown=0)
+            return foo, bar, extra
+
+        result = task.apply(args=(1, 2), propagate=True)
+        assert result.get() == (1, 20, {'foo': 10})
+
+    def test_retry_with_unbindable_request_args(self):
+        task = self.retry_task_mockapply
+        task.push_request(args=(1, 2, 3, 4), kwargs={},
+                          called_directly=False, is_eager=True)
+        try:
+            with pytest.raises(Retry) as exc_info:
+                task.retry(kwargs={'unknown': 5}, countdown=0)
+            assert exc_info.value.sig.args == (1, 2, 3, 4)
+            assert exc_info.value.sig.kwargs == {'unknown': 5}
+        finally:
+            task.pop_request()
+
+    def test_retry_with_kwargs_after_positional_only_arg(self):
+        @self.app.task(bind=True, shared=False)
+        def task(self_, prefix, /, foo, bar):
+            if not self_.request.retries:
+                raise self_.retry(kwargs={'foo': foo + 1}, countdown=0)
+            return prefix, foo, bar
+
+        result = task.apply(args=(10, 1, 2), propagate=True)
+        assert result.get() == (10, 2, 2)
+
+    def test_retry_with_args_preserves_positional_only_arg(self):
+        @self.app.task(bind=True, shared=False)
+        def task(self_, foo, /, bar=None):
+            if not self_.request.retries:
+                raise self_.retry(args=(foo + 1,), countdown=0)
+            return foo, bar
+
+        result = task.apply(args=(1,), kwargs={'bar': 2}, propagate=True)
+        assert result.get() == (2, 2)
+
+    def test_retry_with_keyword_only_argument(self):
+        @self.app.task(bind=True, shared=False)
+        def task(self_, foo, *, label=None):
+            if not self_.request.retries:
+                raise self_.retry(kwargs={'label': 'new'}, countdown=0)
+            return foo, label
+
+        result = task.apply(args=(1,), kwargs={'label': 'old'},
+                            propagate=True)
+        assert result.get() == (1, 'new')
+
+    def test_retry_preserves_arguments_when_not_overridden(self):
+        @self.app.task(bind=True, shared=False)
+        def task(self_, foo, bar=None):
+            if not self_.request.retries:
+                raise self_.retry(countdown=0)
+            return foo, bar
+
+        result = task.apply(args=(1,), kwargs={'bar': 2}, propagate=True)
+        assert result.get() == (1, 2)
+
+    @pytest.mark.parametrize('error_type', (TypeError, ValueError))
+    def test_retry_with_uninspectable_signature(self, error_type):
+        task = self.retry_task_mockapply
+        task.push_request(args=(1, 2), kwargs={},
+                          called_directly=False, is_eager=True)
+        try:
+            with patch('celery.app.task.inspect.signature',
+                       side_effect=error_type):
+                with pytest.raises(Retry) as exc_info:
+                    task.retry(kwargs={'arg1': 3}, countdown=0)
+            assert exc_info.value.sig.args == (1, 2)
+            assert exc_info.value.sig.kwargs == {'arg1': 3}
+        finally:
+            task.pop_request()
+
     def test_signature_from_request__passes_headers(self):
         self.retry_task.push_request()
         self.retry_task.request.headers = {'custom': 10.1}
EOF_NCA_TEST_PATCH_7f3a
: '>>>>> Start Test Output'
pytest -rA --color=no -p no:cacheprovider --continue-on-collection-errors t/unit/tasks/test_tasks.py
: '>>>>> End Test Output'
git checkout bff6c2f5390c3abda5bb02bdd1eabb99891f5970 -- t/integration/test_tasks.py t/unit/tasks/test_tasks.py
