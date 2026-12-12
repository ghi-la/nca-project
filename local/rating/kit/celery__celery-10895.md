# celery__celery-10895

- repo: `celery/celery`, created: 2026-10-19, base_commit: `bff6c2f5390c`
- PR: https://github.com/celery/celery/pull/10895
- issue: https://github.com/celery/celery/issues/6494
- FAIL_TO_PASS: 12 tests, PASS_TO_PASS: 147 tests, collection_error: **no**

## 1. Issue (what the agent sees)

Arguments specification when retrying task has to match the form used for calling the task
# Checklist
* [x] I have verified that the issue exists against the `master` branch of Celery.
* [ ] This has already been asked to the [discussion group](https://groups.google.com/forum/#!forum/celery-users) first.
* [x] I have read the relevant section in the
  [contribution guide](http://docs.celeryproject.org/en/latest/contributing.html#other-bugs)
  on reporting bugs.
* [x] I have checked the [issues list](https://github.com/celery/celery/issues?q=is%3Aissue+label%3A%22Issue+Type%3A+Bug+Report%22+-label%3A%22Category%3A+Documentation%22)
  for similar or identical bug reports.
* [x] I have checked the [pull requests list](https://github.com/celery/celery/pulls?q=is%3Apr+label%3A%22PR+Type%3A+Bugfix%22+-label%3A%22Category%3A+Documentation%22)
  for existing proposed fixes.
* [x] I have checked the [commit log](https://github.com/celery/celery/commits/master)
  to find out if the bug was already fixed in the master branch.
* [x] I have included all related issues and possible duplicate issues
  in this issue (If there are none, check this box anyway).

## Mandatory Debugging Information
* [x] I have included the output of ``celery -A proj report`` in the issue.
    (if you are not able to do this, then at least specify the Celery
     version affected).
* [x] I have verified that the issue exists against the `master` branch of Celery.
* [x] I have included the contents of ``pip freeze`` in the issue.
* [x] I have included all the versions of all the external dependencies required
  to reproduce this bug.

## Environment & Settings
**Celery version**: `5.0.2 (singularity)`

<details>
<summary><b><code>celery report</code> Output: </b></summary>
<p>

```
software -> celery:5.0.2 (singularity) kombu:5.0.2 py:3.6.9
            billiard:3.6.3.0 py-amqp:5.0.2
platform -> system:Linux arch:64bit, ELF
            kernel version:5.3.0-59-generic imp:CPython
loader   -> celery.loaders.app.AppLoader
settings -> transport:amqp results:disabled

deprecated_settings: None
broker_url: 'amqp://test:********@192.168.84.224:5672/test_vhost'
```

</p>
</details>

# Steps to Reproduce
### Python Packages
<details>
<summary><b><code>pip freeze</code> Output:</b></summary>
<p>

```
amqp==5.0.2
billiard==3.6.3.0
celery==5.0.2
click==7.1.2
click-didyoumean==0.0.3
click-repl==0.1.6
importlib-metadata==3.0.0
kombu==5.0.2
pkg-resources==0.0.0
prompt-toolkit==3.0.8
pytz==2020.4
six==1.15.0
vine==5.0.0
wcwidth==0.2.5
zipp==3.4.0
```

</p>
</details>

## Minimally Reproducible Test Case
<details>
<p>

Task definition:


```python
from celery import Celery

app = Celery('tasks')
app.conf.update({
    'broker_url': 'amqp://test:secret@192.168.84.224:5672/test_vhost'
})

@app.task(bind=True)
def retry(self, foo, bar=None):
    self.retry(args=(foo, bar), countdown=5)
```

Run worker:


```
celery -A tasks worker --loglevel=INFO
```

Submit task:


```python
from tasks import retry

retry.apply_async(kwargs={'foo': 1, 'bar': 'baz'})
```

</p>
</details>

# Expected Behavior
When retrying the task using `self.retry`, I can provide the task arguments either using `args` or `kwargs` (or mix both).

# Actual Behavior
When retrying the task using `self.retry`, I have to supply the task arguments in the same form as was used to call the task originally, otherwise an exception is raised:

```
 -------------- celery@jinx v5.0.2 (singularity)
--- ***** ----- 
-- ******* ---- Linux-5.3.0-59-generic-x86_64-with-Ubuntu-18.04-bionic 2020-11-23 12:32:02
- *** --- * --- 
- ** ---------- [config]
- ** ---------- .> app:         tasks:0x7fed5c609ba8
- ** ---------- .> transport:   amqp://test:**@192.168.84.224:5672/test_vhost
- ** ---------- .> results:     disabled://
- *** --- * --- .> concurrency: 4 (prefork)
-- ******* ---- .> task events: OFF (enable -E to monitor tasks in this worker)
--- ***** ----- 
 -------------- [queues]
                .> celery           exchange=celery(direct) key=celery
                

[tasks]
  . tasks.retry

[2020-11-23 12:32:02,653: INFO/MainProcess] Connected to amqp://test:**@192.168.84.224:5672/test_vhost
[2020-11-23 12:32:02,664: INFO/MainProcess] mingle: searching for neighbors
[2020-11-23 12:32:03,731: INFO/MainProcess] mingle: all alone
[2020-11-23 12:32:03,765: INFO/MainProcess] celery@jinx ready.
[2020-11-23 12:32:06,515: INFO/MainProcess] Received task: tasks.retry[1346d9aa-22da-4de2-a0f4-e42bd8cab57d]  
[2020-11-23 12:32:06,520: WARNING/ForkPoolWorker-2] Task tasks.retry[1346d9aa-22da-4de2-a0f4-e42bd8cab57d] reject requeue=False: retry() got multiple values for argument 'foo'
Traceback (most recent call last):
  File "/home/pasmen/tmp/x-celery-retry-bug/venv/lib/python3.6/site-packages/celery/app/task.py", line 720, in retry
    S.apply_async()
  File "/home/pasmen/tmp/x-celery-retry-bug/venv/lib/python3.6/site-packages/celery/canvas.py", line 225, in apply_async
    return _apply(args, kwargs, **options)
  File "/home/pasmen/tmp/x-celery-retry-bug/venv/lib/python3.6/site-packages/celery/app/task.py", line 526, in apply_async
    check_arguments(*(args or ()), **(kwargs or {}))
TypeError: retry() got multiple values for argument 'foo'

During handling of the above exception, another exception occurred:

Traceback (most recent call last):
  File "/home/pasmen/tmp/x-celery-retry-bug/venv/lib/python3.6/site-packages/celery/app/trace.py", line 409, in trace_task
    R = retval = fun(*args, **kwargs)
  File "/home/pasmen/tmp/x-celery-retry-bug/venv/lib/python3.6/site-packages/celery/app/trace.py", line 701, in __protected_call__
    return self.run(*args, **kwargs)
  File "/home/pasmen/tmp/x-celery-retry-bug/tasks.py", line 10, in retry
    self.retry(args=(foo, bar), countdown=5)
  File "/home/pasmen/tmp/x-celery-retry-bug/venv/lib/python3.6/site-packages/celery/app/task.py", line 722, in retry
    raise Reject(exc, requeue=False)
celery.exceptions.Reject: (TypeError("retry() got multiple values for argument 'foo'",), False)
```

The exception is raised in both cases, i.e. when calling the task providing arguments using `args` and then using `kwargs` in `self.retry`, and the other way around, when calling the task with `kwargs` and using `args` in `self.retry`. When I use the same form in `self.retry` as was used when calling the task, everything works without an error.

This seems to come from [`signature_from_request`](https://github.com/celery/celery/blob/e2031688284484d5b5a57ba29cd9cae2d9a81e39/celery/app/task.py#L592) method or `Task` class. Both `args` and `kwargs` are take from the request if they are `None` in `self.retry` call which leads to the described behavior. There is nothing about it in the documentation and I believe the task itself shouldn't assume anything about how it was called originally in orded to successfully call `self.retry`.

## 2. Gold patch

```diff
diff --git a/CONTRIBUTORS.txt b/CONTRIBUTORS.txt
index ceedb08a75f..fe48a3cd91d 100644
--- a/CONTRIBUTORS.txt
+++ b/CONTRIBUTORS.txt
@@ -315,3 +315,4 @@ Phan Kỳ, 2026/08/28
 Arockia Rajamanickam, 2026/08/29
 Michał Furgała, 2026/09/29
 Hassan Rady, 2026/09/30
+Stanislav Shkolnyi, 2026/10/18
diff --git a/celery/app/task.py b/celery/app/task.py
index ba6dc29569e..94f02f849fc 100644
--- a/celery/app/task.py
+++ b/celery/app/task.py
@@ -1,4 +1,5 @@
 """Task implementation: request context and the task base class."""
+import inspect
 import sys
 import types
 
@@ -861,6 +862,43 @@ def retry(self, args=None, kwargs=None, exc=None, throw=True,
         if not eta and countdown is None:
             countdown = self.default_retry_delay
 
+        # Explicit args/kwargs can change how a task's parameters are passed
+        # on retry. Keep inherited values that do not conflict with the new
+        # calling convention (see #6494).
+        if ((args is not None and kwargs is None and request.kwargs) or
+                (kwargs is not None and args is None and request.args)):
+            try:
+                signature = inspect.signature(self.run)
+            except (TypeError, ValueError):
+                pass  # Let normal task argument validation handle this case.
+            else:
+                if args is not None:
+                    positional = [
+                        p for p in signature.parameters.values()
+                        if p.kind in (inspect.Parameter.POSITIONAL_ONLY,
+                                      inspect.Parameter.POSITIONAL_OR_KEYWORD)
+                    ]
+                    kwargs = dict(request.kwargs)
+                    for p in positional[:len(args)]:
+                        if p.kind == inspect.Parameter.POSITIONAL_OR_KEYWORD:
+                            kwargs.pop(p.name, None)
+                else:
+                    # An explicit keyword may replace an inherited positional
+                    # argument. Bind inherited values to names so *args and
+                    # positional-only parameters keep their original positions.
+                    try:
+                        bound = signature.bind_partial(*request.args)
+                    except TypeError:
+                        pass  # Let normal task argument validation handle this case.
+                    else:
+                        kwargs = dict(kwargs)
+                        for name in list(kwargs):
+                            if (name in bound.arguments and
+                                    signature.parameters[name].kind ==
+                                    inspect.Parameter.POSITIONAL_OR_KEYWORD):
+                                bound.arguments[name] = kwargs.pop(name)
+                        args, kwargs = bound.args, {**bound.kwargs, **kwargs}
+
         is_eager = request.is_eager
         S = self.signature_from_request(
             request, args, kwargs,
diff --git a/t/integration/tasks.py b/t/integration/tasks.py
index 484186cf4ef..29dccbd81ee 100644
--- a/t/integration/tasks.py
+++ b/t/integration/tasks.py
@@ -289,6 +289,26 @@ def retry_unpickleable(self, foo, bar, *, retry_kwargs):
     raise self.retry(exc=UnpickleableException(foo, bar), **retry_kwargs)
 
 
+@shared_task(bind=True, max_retries=1)
+def retry_with_args_after_kwargs(self, foo, bar, label=None):
+    if not self.request.retries:
+        raise self.retry(args=(foo + 1, bar + 1), countdown=0)
+    return {
+        'foo': foo, 'bar': bar, 'label': label,
+        'retries': self.request.retries, 'is_eager': self.request.is_eager,
+    }
+
+
+@shared_task(bind=True, max_retries=1)
+def retry_with_kwargs_after_args(self, foo, bar):
+    if not self.request.retries:
+        raise self.retry(kwargs={'foo': foo + 1}, countdown=0)
+    return {
+        'foo': foo, 'bar': bar,
+        'retries': self.request.retries, 'is_eager': self.request.is_eager,
+    }
+
+
 @shared_task(bind=True, expires=120.0, max_retries=1)
 def retry_once(self, *args, expires=None, max_retries=1, countdown=0.1):
     """Task that fails and is retried. Returns the number of retries."""
```

## 3. Test patch

```diff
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
```

## 4. FAIL_TO_PASS tests

- `t/unit/tasks/test_tasks.py::test_task_retries::test_retry_does_not_mutate_explicit_kwargs_with_varargs`
- `t/unit/tasks/test_tasks.py::test_task_retries::test_retry_keeps_positional_only_name_in_extra_kwargs`
- `t/unit/tasks/test_tasks.py::test_task_retries::test_retry_with_args_after_initial_kwargs`
- `t/unit/tasks/test_tasks.py::test_task_retries::test_retry_with_kwargs_after_initial_args`
- `t/unit/tasks/test_tasks.py::test_task_retries::test_retry_with_kwargs_after_positional_only_arg`
- `t/unit/tasks/test_tasks.py::test_task_retries::test_retry_with_kwargs_overriding_last_positional`
- `t/unit/tasks/test_tasks.py::test_task_retries::test_retry_with_kwargs_overriding_multiple_varargs_parameters`
- `t/unit/tasks/test_tasks.py::test_task_retries::test_retry_with_kwargs_overriding_one_parameter_before_varargs[retry_kwargs0-expected0]`
- `t/unit/tasks/test_tasks.py::test_task_retries::test_retry_with_kwargs_overriding_one_parameter_before_varargs[retry_kwargs1-expected1]`
- `t/unit/tasks/test_tasks.py::test_task_retries::test_retry_with_kwargs_overriding_varargs`
- `t/unit/tasks/test_tasks.py::test_task_retries::test_retry_with_uninspectable_signature[TypeError]`
- `t/unit/tasks/test_tasks.py::test_task_retries::test_retry_with_uninspectable_signature[ValueError]`
