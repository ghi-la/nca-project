# celery__celery-10921

- repo: `celery/celery`, created: 2026-10-21, base_commit: `db0da7c5a934`
- PR: https://github.com/celery/celery/pull/10921
- issue: https://github.com/celery/celery/issues/10911
- FAIL_TO_PASS: 5 tests, PASS_TO_PASS: 170 tests, collection_error: **no**

## 1. Issue (what the agent sees)

DatabaseBackend ignores its documented retry defaults
# Checklist
- [x] I have verified that the issue exists against the `main` branch of Celery.
- [ ] This has already been asked to the [discussions forum](https://github.com/celery/celery/discussions) first.
- [x] I have read the relevant section in the
  [contribution guide](https://docs.celeryq.dev/en/main/contributing.html#other-bugs)
  on reporting bugs.
- [x] I have checked the [issues list](https://github.com/celery/celery/issues?q=is%3Aissue+label%3A%22Issue+Type%3A+Bug+Report%22+-label%3A%22Category%3A+Documentation%22)
  for similar or identical bug reports.
- [x] I have checked the [pull requests list](https://github.com/celery/celery/pulls?q=is%3Apr+label%3A%22PR+Type%3A+Bugfix%22+-label%3A%22Category%3A+Documentation%22)
  for existing proposed fixes.
- [x] I have checked the [commit log](https://github.com/celery/celery/commits/main)
  to find out if the bug was already fixed in the main branch.
- [x] I have included all related issues and possible duplicate issues
  in this issue (If there are none, check this box anyway).
- [ ] I have tried to reproduce the issue with [pytest-celery](https://docs.celeryq.dev/projects/pytest-celery/en/latest/userguide/celery-bug-report.html) and added the reproduction script below.

## Mandatory Debugging Information

- [x] I have included the output of ``celery -A proj report`` in the issue.
    (if you are not able to do this, then at least specify the Celery
     version affected).
- [x] I have verified that the issue exists against the `main` branch of Celery.
- [x] I have included the contents of ``pip freeze`` in the issue.
- [x] I have included all the versions of all the external dependencies required
  to reproduce this bug.

## Optional Debugging Information
- [x] I have tried reproducing the issue on more than one Python version
  and/or implementation.
- [x] I have tried reproducing the issue on more than one message broker and/or
  result backend.
- [ ] I have tried reproducing the issue on more than one version of the message
  broker and/or result backend.
- [ ] I have tried reproducing the issue on more than one operating system.
- [ ] I have tried reproducing the issue on more than one workers pool.
- [x] I have tried reproducing the issue with autoscaling, retries,
  ETA/Countdown & rate limits disabled.
- [x] I have tried reproducing the issue after downgrading
  and/or upgrading Celery and its dependencies.

## Related Issues and Possible Duplicates

#### Related Issues

- #10130 added these defaults, to fix #6540.
- #10334 also assumes these defaults are on.

#### Possible Duplicates

- None

## Environment & Settings
**Celery version**: 5.7.0rc1 (collider). It also happens on 5.7.0a1, 5.7.0b1 and main (`d6d754e`). 5.6.3 and older retry these errors with a `@retry` decorator.

<details>
<summary><b><code>celery report</code> Output:</b></summary>
<p>

```
software -> celery:5.7.0rc1 (collider) kombu:5.7.0rc1 py:3.13.16
            billiard:4.3.1 py-amqp:5.4.1
platform -> system:Linux arch:64bit, ELF
            kernel version:6.18.44-fc-v139 imp:CPython
loader   -> celery.loaders.app.AppLoader
settings -> transport:amqp results:db+sqlite:///results.db

result_backend: 'db+sqlite:///results.db'
deprecated_settings: None
```

</p>
</details>

# Steps to Reproduce

## Required Dependencies
- **Minimal Python Version**: N/A or Unknown
- **Minimal Celery Version**: 5.7.0a1
- **Minimal Kombu Version**: N/A or Unknown
- **Minimal Broker Version**: N/A or Unknown
- **Minimal Result Backend Version**: N/A or Unknown
- **Minimal OS and/or Kernel Version**: N/A or Unknown
- **Minimal Broker Client Version**: N/A or Unknown
- **Minimal Result Backend Client Version**: N/A or Unknown

### Python Packages
<details>
<summary><b><code>pip freeze</code> Output:</b></summary>
<p>

```
amqp==5.4.1
billiard==4.3.1
celery==5.7.0rc1
click==8.5.0
click-didyoumean==0.3.1
click-plugins==1.1.1.2
click-repl==0.4.1
kombu==5.7.0rc1
packaging==26.3
prompt-toolkit==3.0.53
python-dateutil==2.9.0.post0
redis==8.1.0
six==1.17.0
sqlalchemy==2.1.5
typing-extensions==4.16.0
tzdata==2026.4
tzlocal==5.4.4
vine==5.1.0
wcwidth==0.9.3
```

</p>
</details>

### Other Dependencies
<details>
<p>
N/A. The scripts use SQLite, and you don't need a broker.
</p>
</details>

## Minimally Reproducible Test Case

<details>
<summary><code>check.py</code> and <code>dropped.py</code></summary>
<p>

```python
# check.py
from celery import Celery

app = Celery(backend="db+sqlite:///results.db")
print("always_retry:", app.backend.always_retry, "max_retries:", app.backend.max_retries)
```

```python
# dropped.py
from unittest.mock import patch

from sqlalchemy.exc import OperationalError

from celery import Celery, states, uuid

app = Celery(backend="db+sqlite:///results.db")
backend = app.backend
real_session = backend.ResultSession
calls = []


def session_that_drops_once(*args, **kwargs):
    calls.append(1)
    if len(calls) == 1:  # the database drops the first connection
        raise OperationalError("SELECT 1", {}, Exception("server closed the connection"))
    return real_session(*args, **kwargs)


task_id = uuid()
with patch.object(backend, "ResultSession", session_that_drops_once):
    backend.store_result(task_id, 42, states.SUCCESS)
print("stored:", backend.get_task_meta(task_id, cache=False)["status"])
```

</p>
</details>

# Expected Behavior

The docs for `result_backend_always_retry` say that in 5.7 the database backend turns it on by default, to keep the retries it had before. So `check.py` should print:

```
always_retry: True max_retries: 3
```

And `dropped.py` should print `stored: SUCCESS`, as every release from 4.4.7 to 5.6.3 does.

# Actual Behavior

```
always_retry: False max_retries: inf
```

`dropped.py` doesn't retry. It fails on the first dropped connection:

```
sqlalchemy.exc.OperationalError: (builtins.Exception) server closed the connection
```

PR #10130 removed the `@retry` decorator and set the new defaults with `conf.get('result_backend_always_retry', True)` and `conf.get('result_backend_max_retries', 3)`. Both settings always have a value in `celery/app/defaults.py` (`False` and `inf`), so `conf.get` never falls back to `True` and `3`. The tests in `t/unit/backends/test_database.py` all set the option, so they never see the defaults.

So 5.7 gives up on errors that 5.6 retried, and loses those results. In a fault test, Postgres went down every few seconds while 200 tasks ran. Main lost 87 results and 5.6.3 lost 58. With `result_backend_always_retry=True` and unlimited `max_retries`, main lost none.

I have a patch that applies the 5.7 defaults only when the user hasn't set the option, with `Settings.value_set_for()`. I can open a PR.

## 2. Gold patch

```diff
diff --git a/celery/app/utils.py b/celery/app/utils.py
index 6039873ff74..6c7107581bf 100644
--- a/celery/app/utils.py
+++ b/celery/app/utils.py
@@ -146,7 +146,9 @@ def without_defaults(self):
         return Settings({}, self.maps[:-1])
 
     def value_set_for(self, key):
-        return key in self.without_defaults()
+        self.finalize()
+        # Also find settings given with a namespace or an old setting name.
+        return key in Settings({}, self.maps[:-1], self._keys, self.prefix)
 
     def find_option(self, name, namespace=''):
         """Search for option by name.
diff --git a/celery/backends/database/__init__.py b/celery/backends/database/__init__.py
index e0d7523b23f..a740574c3fe 100644
--- a/celery/backends/database/__init__.py
+++ b/celery/backends/database/__init__.py
@@ -68,8 +68,12 @@ def __init__(self, dburi=None, engine_options=None, url=None, **kwargs):
         # Override retry defaults to preserve backward compatibility.
         # Previously, DatabaseBackend used a custom @retry decorator that always
         # retried with max_retries=3. We maintain this behavior by default.
-        self.always_retry = conf.get('result_backend_always_retry', True)
-        self.max_retries = conf.get('result_backend_max_retries', 3)
+        # Both settings always have a value, so check if the user set them.
+        # None also means the default.
+        if not conf.value_set_for('result_backend_always_retry') or self.always_retry is None:
+            self.always_retry = True
+        if not conf.value_set_for('result_backend_max_retries') or self.max_retries is None:
+            self.max_retries = 3
 
         if self.extended_result:
             self.task_cls = TaskExtended
diff --git a/docs/userguide/configuration.rst b/docs/userguide/configuration.rst
index 3a75eac28ee..167a49a928d 100644
--- a/docs/userguide/configuration.rst
+++ b/docs/userguide/configuration.rst
@@ -902,7 +902,7 @@ Default: :const:`False`
     setting to :const:`True` by default to preserve backward compatibility
     with the automatic retry behavior that was previously provided by an
     internal ``@retry`` decorator. Other backends continue to default to
-    :const:`False`.
+    :const:`False`. Setting it to :const:`None` also gives :const:`True`.
 
 If enabled, the backend will try to retry on the event of recoverable
 exceptions instead of propagating the exception.
@@ -942,6 +942,7 @@ Default: Inf
     setting to ``3`` by default to preserve backward compatibility with the
     behavior previously provided by an internal ``@retry`` decorator.
     Other backends continue to default to :const:`Inf` (unlimited retries).
+    Setting it to :const:`None` also gives ``3``.
 
 This is the maximum number of retries in case of recoverable exceptions.
```

## 3. Test patch

```diff
diff --git a/t/unit/app/test_utils.py b/t/unit/app/test_utils.py
index d5507b440f2..933804a74b6 100644
--- a/t/unit/app/test_utils.py
+++ b/t/unit/app/test_utils.py
@@ -34,6 +34,17 @@ def test_copy_app_settings(self, copy_fun, configured, namespace, config):
             assert copied.task_always_eager is False
             assert app.conf.task_always_eager is True
 
+    @pytest.mark.parametrize('namespace, config', [
+        (None, {'task_always_eager': True}),
+        ('CELERY', {'CELERY_TASK_ALWAYS_EAGER': True}),
+        (None, {'CELERY_ALWAYS_EAGER': True}),
+    ])
+    def test_value_set_for(self, namespace, config):
+        with self.Celery(set_as_current=False) as app:
+            app.config_from_object(config, namespace=namespace)
+            assert app.conf.value_set_for('task_always_eager')
+            assert not app.conf.value_set_for('task_eager_propagates')
+
     @pytest.mark.parametrize('copy_fun', [lambda settings: settings.copy(), copy])
     @pytest.mark.parametrize('cleared', [False, True])
     def test_copy_preserves_deprecated_settings(self, copy_fun, cleared):
diff --git a/t/unit/backends/test_database.py b/t/unit/backends/test_database.py
index 33c52ed707c..639ce575f3a 100644
--- a/t/unit/backends/test_database.py
+++ b/t/unit/backends/test_database.py
@@ -398,6 +398,30 @@ def test_without_fallback_exc_reaching_max_retries(self):
             self.app.conf.result_backend_always_retry = prev
             self.app.conf.result_backend_max_retries = prev_max_retries
 
+    def test_retry_settings_defaults(self):
+        tb = DatabaseBackend(self.uri, app=self.app)
+        assert tb.always_retry is True
+        assert tb.max_retries == 3
+
+    def test_retry_settings_set_to_none_use_the_defaults(self):
+        self.app.conf.result_backend_always_retry = None
+        self.app.conf.result_backend_max_retries = None
+        tb = DatabaseBackend(self.uri, app=self.app)
+        assert tb.always_retry is True
+        assert tb.max_retries == 3
+
+    @pytest.mark.parametrize('config', [
+        {'result_backend_always_retry': False, 'result_backend_max_retries': 0},
+        # The old setting names
+        {'CELERY_RESULT_BACKEND_ALWAYS_RETRY': False, 'CELERY_RESULT_BACKEND_MAX_RETRIES': 0},
+    ])
+    def test_retry_settings_from_config_object(self, config):
+        with self.Celery(set_as_current=False) as app:
+            app.config_from_object(config)
+            tb = DatabaseBackend(self.uri, app=app)
+            assert tb.always_retry is False
+            assert tb.max_retries == 0
+
     def test_missing_dburi_raises_ImproperlyConfigured(self):
         self.app.conf.database_url = None
         with pytest.raises(ImproperlyConfigured):
```

## 4. FAIL_TO_PASS tests

- `t/unit/app/test_utils.py::test_Settings::test_value_set_for[CELERY-config1]`
- `t/unit/app/test_utils.py::test_Settings::test_value_set_for[None-config0]`
- `t/unit/app/test_utils.py::test_Settings::test_value_set_for[None-config2]`
- `t/unit/backends/test_database.py::test_DatabaseBackend::test_retry_settings_defaults`
- `t/unit/backends/test_database.py::test_DatabaseBackend::test_retry_settings_set_to_none_use_the_defaults`
