# celery__celery-10838

- repo: `celery/celery`, created: 2026-10-11, base_commit: `155a8f720b01`
- PR: https://github.com/celery/celery/pull/10838
- issue: https://github.com/celery/celery/issues/6430
- FAIL_TO_PASS: 4 tests, PASS_TO_PASS: 183 tests, collection_error: **no**

## 1. Issue (what the agent sees)

errback arity check does not account for args in the errback signature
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
     version affected).1
* [x] I have verified that the issue exists against the `master` branch of Celery.
* [ ] I have included the contents of ``pip freeze`` in the issue.
* [ ] I have included all the versions of all the external dependencies required
  to reproduce this bug.

## Optional Debugging Information
<!--
Try some of the below if you think they are relevant.
It will help us figure out the scope of the bug and how many users it affects.
-->


* [ ] I have tried reproducing the issue on more than one Python version
  and/or implementation.
* [ ] I have tried reproducing the issue on more than one message broker and/or
  result backend.
* [ ] I have tried reproducing the issue on more than one version of the message
  broker and/or result backend.
* [ ] I have tried reproducing the issue on more than one operating system.
* [ ] I have tried reproducing the issue on more than one workers pool.
* [ ] I have tried reproducing the issue with autoscaling, retries,
  ETA/Countdown & rate limits disabled.
* [ ] I have tried reproducing the issue after downgrading
  and/or upgrading Celery and its dependencies.

## Related Issues and Possible Duplicates
<!--
Please make sure to search and mention any related issues
or possible duplicates to this issue as requested by the checklist above.

This may or may not include issues in other repositories that the Celery project
maintains or other repositories that are dependencies of Celery.

If you don't know how to mention issues, please refer to Github's documentation
on the subject: https://help.github.com/en/articles/autolinked-references-and-urls#issues-and-pull-requests
-->

#### Related Issues
* None

#### Possible Duplicates
* None

## Environment & Settings
<!-- Include the contents of celery --version below -->
**Celery version**: 5.0.1
<!-- Include the output of celery -A proj report below -->
<details>
<summary><b><code>celery report</code> Output:</b></summary>
<p>

```

```

</p>
</details>

# Steps to Reproduce
## Required Dependencies
<!-- Please fill the required dependencies to reproduce this issue -->


* **Minimal Python Version**: N/A or Unknown
* **Minimal Celery Version**: N/A or Unknown
* **Minimal Kombu Version**: N/A or Unknown
* **Minimal Broker Version**: N/A or Unknown
* **Minimal Result Backend Version**: N/A or Unknown
* **Minimal OS and/or Kernel Version**: N/A or Unknown
* **Minimal Broker Client Version**: N/A or Unknown
* **Minimal Result Backend Client Version**: N/A or Unknown

### Python Packages
<!-- Please fill the contents of pip freeze below -->
<details>
<summary><b><code>pip freeze</code> Output:</b></summary>
<p>

```

```

</p>
</details>

### Other Dependencies
<!--
Please provide system dependencies, configuration files
and other dependency information if applicable
-->
<details>
<p>
N/A
</p>
</details>

## Minimally Reproducible Test Case
<!--
Please provide a reproducible test case.
Refer to the Reporting Bugs section in our contribution guide.

We prefer submitting test cases in the form of a PR to our integration test suite.
If you can provide one, please mention the PR number below.
If not, please attach the most minimal code example required to reproduce the issue below.
If the test case is too large, please include a link to a gist or a repository below.
-->

<details>
<p>

```python
import celery

app = celery.Celery(broker="redis://", backend="redis://")

@app.task
def handle_error(parent_uuid, foo, bar, baz):
    print("Called errback", parent_uuid, foo, bar, baz)

@app.task
def fail():
    raise Exception

def run():
    fail.apply_async(link_error=handle_error.s(1, 2, 3))
```

</p>
</details>

# Expected Behavior
errback should be called with the 3 args provided in the signature and old style errback calling rules should apply (ie, get sparent task UUID).

# Actual Behavior
New style errback calling (ie. request, exc, traceback) is applied to the errback resulting in a TypeError:


```

  File "celery/celery/app/trace.py", line 362, in on_error
    R = I.handle_error_state(
  File "celery/celery/app/trace.py", line 165, in handle_error_state
    return {
  File "celery/celery/app/trace.py", line 212, in handle_failure
    task.backend.mark_as_failure(
  File "celery/celery/backends/base.py", line 170, in mark_as_failure
    self._call_task_errbacks(request, exc, traceback)
  File "celery/celery/backends/base.py", line 194, in _call_task_errbacks
    errback(request, exc, traceback)
  File "celery/celery/canvas.py", line 174, in __call__
    return self.type(*args, **kwargs)
  File "celery/celery/app/trace.py", line 702, in __protected_call__
    return orig(self, *args, **kwargs)
  File "celery/celery/app/task.py", line 388, in __call__
    return self.run(*args, **kwargs)
TypeError: handle_error() takes 4 positional arguments but 6 were given
```

## 2. Gold patch

```diff
diff --git a/celery/backends/base.py b/celery/backends/base.py
index 19837ca74a9..fd9843f5a6b 100644
--- a/celery/backends/base.py
+++ b/celery/backends/base.py
@@ -339,6 +339,20 @@ def _fail_chain(self, chain, exc, traceback=None,
                 if chord_body is not None:
                     chain_elems.append(chord_body)
 
+    def _errback_arity_greater(self, errback, n):
+        header = errback.type.__header__
+        if not errback.immutable and (errback.args or errback.kwargs):
+            try:
+                # Only count remaining arguments; task_id precedes stored args
+                # at invocation, although partial binds them from the left.
+                return arity_greater(
+                    partial(header, *errback.args, **errback.kwargs), n,
+                )
+            except (TypeError, ValueError):
+                # Keep invalid calls isolated by the original classification.
+                return arity_greater(header, n)
+        return arity_greater(header, n)
+
     def _call_task_errbacks(self, request, exc, traceback):
         old_signature = []
         for errback in request.errbacks:
@@ -358,7 +372,9 @@ def _call_task_errbacks(self, request, exc, traceback):
                         # workaround to support tasks with bind=True executed as
                         # link errors. Otherwise, retries can't be used
                         not isinstance(errback.type.__header__, partial) and
-                        arity_greater(errback.type.__header__, 1)
+                        # Classify the arguments still supplied by the failure,
+                        # not arguments already stored on a mutable signature.
+                        self._errback_arity_greater(errback, 1)
                 ):
                     try:
                         errback(request, exc, traceback)
diff --git a/t/integration/tasks.py b/t/integration/tasks.py
index bd70116cb7a..ac6263c30b3 100644
--- a/t/integration/tasks.py
+++ b/t/integration/tasks.py
@@ -506,6 +506,16 @@ def errback_new_style(request, exc, tb):
     return request.id
 
 
+@shared_task
+def errback_old_style_with_args(request_id, label):
+    redis_echo(label, redis_key=request_id)
+
+
+@shared_task
+def errback_new_style_with_args(request, exc, tb, label):
+    redis_echo(label, redis_key=request.id)
+
+
 @shared_task
 def replaced_with_me():
     return True
```

## 3. Test patch

```diff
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
```

## 4. FAIL_TO_PASS tests

- `t/unit/backends/test_base.py::test_BaseBackend_dict::test_old_style_errback_with_partial_arguments[False-False]`
- `t/unit/backends/test_base.py::test_BaseBackend_dict::test_old_style_errback_with_partial_arguments[False-True]`
- `t/unit/backends/test_base.py::test_BaseBackend_dict::test_old_style_errback_with_partial_arguments[True-False]`
- `t/unit/backends/test_base.py::test_BaseBackend_dict::test_old_style_errback_with_partial_arguments[True-True]`
