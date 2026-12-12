# celery__celery-10884

- repo: `celery/celery`, created: 2026-10-18, base_commit: `2e22ce074cec`
- PR: https://github.com/celery/celery/pull/10884
- issue: https://github.com/celery/celery/issues/10883
- FAIL_TO_PASS: 5 tests, PASS_TO_PASS: 251 tests, collection_error: **no**

## 1. Issue (what the agent sees)

Request.revoked() ignores later stamped headers: revoke_by_stamped_headers fails to revoke a task when an earlier flagged header doesn't match
# Checklist
- [x] I have verified that the issue exists against the `main` branch of Celery.
- [ ] This has already been asked to the [discussions forum](https://github.com/celery/celery/discussions) first.
- [x] I have read the relevant section in the
  [contribution guide](https://docs.celeryq.dev/en/main/contributing.html#other-bugs)
  on reporting bugs.
- [x] I have checked the [issues list](https://github.com/celery/celery/issues?q=is%3Aissue+label%3A%22Issue+Type%3A+Bug+Report%22+-label%3A%22Category%3A+Documentation%22) for similar or identical bug reports.
- [x] I have checked the [pull requests list](https://github.com/celery/celery/pulls?q=is%3Apr+label%3A%22PR+Type%3A+Bugfix%22+-label%3A%22Category%3A+Documentation%22) for existing proposed fixes.
- [x] I have checked the [commit log](https://github.com/celery/celery/commits/main) to find out if the bug was already fixed in the main branch.
- [x] I have included all related issues and possible duplicate issues
  in this issue (If there are none, check this box anyway).
- [x] I have tried to reproduce the issue with a minimal standalone script (below).

## Mandatory Debugging Information

- [x] I have included the output of ``celery -A proj report`` in the issue.
    (if you are not able to do this, then at least specify the Celery
     version affected).
- [x] I have verified that the issue exists against the `main` branch of Celery.
- [x] I have included the contents of ``pip freeze`` in the issue.
- [x] I have included all the versions of all the external dependencies required
  to reproduce this bug.

## Related Issues and Possible Duplicates

#### Related Issues

- None

#### Possible Duplicates

- None

## Environment & Settings
**Celery version**: 5.7.0b1 (main)

# Steps to Reproduce

## Required Dependencies
- **Minimal Python Version**: N/A or Unknown (tested on 3.12.3)
- **Minimal Celery Version**: N/A or Unknown (reproduced on 5.7.0b1 / main)
- **Minimal Kombu Version**: N/A or Unknown (tested with 5.7.0rc1)
- **Minimal Broker Version**: N/A (not broker dependent)
- **Minimal Result Backend Version**: N/A (not backend dependent)
- **Minimal OS and/or Kernel Version**: N/A or Unknown
- **Minimal Broker Client Version**: N/A
- **Minimal Result Backend Client Version**: N/A

### Python Packages
<details>
<summary><b><code>pip freeze</code> Output (relevant packages):</b></summary>
<p>

```
amqp==5.4.1
billiard==4.3.1
click==8.3.1
kombu==5.7.0rc1
python-dateutil==2.9.0.post0
tzlocal==5.4.4
vine==5.1.0
```

</p>
</details>

## Minimally Reproducible Test Case

<details>
<p>

```python
from unittest.mock import Mock

from celery import Celery
from celery.worker import state
from celery.worker.control import revoke_by_stamped_headers
from celery.worker.request import Request
from kombu.utils.uuid import uuid

app = Celery('repro', set_as_current=False, broker='memory://',
             backend='cache+memory://')


@app.task(shared=False)
def add(x, y):
    return x + y


def make_request(stamps):
    tid = uuid()
    msg = Mock()
    msg.headers = {
        'id': tid, 'task': add.name, 'stamped_headers': list(stamps),
        'stamps': stamps, 'argsrepr': '', 'kwargsrepr': '', 'origin': 'x',
        'retries': 0, 'timelimit': [None, None],
    }
    msg.payload = ([1, 2], {}, {})
    msg.delivery_info = {'exchange': '', 'routing_key': 'celery'}
    msg.properties = {'correlation_id': tid, 'reply_to': 'x'}
    msg.content_type, msg.content_encoding, msg.body = 'application/json', 'utf-8', b''
    return Request(msg, app=app, task=add, on_ack=Mock(), body=([1, 2], {}, {}))


# Flag two headers; only "b" matches the task below.
revoke_by_stamped_headers(Mock(), {'a': ['other'], 'b': ['y']})
print('revoked_stamps:', state.revoked_stamps)

print('task stamped {a: x, b: y} revoked? ->',
      make_request({'a': 'x', 'b': 'y'}).revoked())
```

</p>
</details>

# Expected Behavior
The task is stamped with `{'a': 'x', 'b': 'y'}`, and header `b` with value `y` has been flagged via
`revoke_by_stamped_headers`. The task should be revoked, as a match on any one of its
stamped headers should revoke it. This is also how the `terminate=True` path of
`revoke_by_stamped_headers` behaves: it checks every header.

`revoked()` should return `True`.

# Actual Behavior
`revoked()` returns `False`:

```
revoked_stamps: {'a': ['other'], 'b': ['y']}
task stamped {a: x, b: y} revoked? -> False
```

The task is not revoked and is executed by the worker.

## Root cause
In `Request.revoked()` (`celery/worker/request.py`), the loop over the task's stamped
headers ends with an unconditional `break` after the first header that is present in
`revoked_stamps`, whether or not that header matched:

```python
for stamp in self.stamped_headers:
    if stamp in revoked_stamps:
        ...
        if isinstance(stamped_header, (list, tuple)):
            ...
        else:
            revoked_by_header = any([...])
            revoking_header = {stamp: stamped_header}
        break          # <-- stops even when revoked_by_header is False
```

So only the first flagged header is ever compared, and later headers that would match are
never checked. The result then depends on the order of the headers in the message.

## Proposed fix
Only stop once a stamp has actually matched:

```python
        if revoked_by_header:
            break
```

I have a patch plus a regression test (`test_revoked_by_second_stamped_header` in
`t/unit/worker/test_request.py`) that fails before the change and passes after it, and I'm
happy to open a PR.

## 2. Gold patch

```diff
diff --git a/celery/worker/control.py b/celery/worker/control.py
index 265e159cc07..f29e956440a 100644
--- a/celery/worker/control.py
+++ b/celery/worker/control.py
@@ -202,8 +202,11 @@ def revoke_by_stamped_headers(state, headers, terminate=False, signal=None, **kw
             # if so, check if any stamps match a revoked stamp
             for expected_header_key, expected_header_value in headers.items():
                 if expected_header_key in req.stamps:
+                    actual_header = req.stamps.get(expected_header_key)
+                    if actual_header is None:
+                        continue
                     expected_header_value = maybe_list(expected_header_value)
-                    actual_header = maybe_list(req.stamps[expected_header_key])
+                    actual_header = maybe_list(actual_header)
                     matching_stamps_for_request = set(actual_header) & set(expected_header_value)
                     # Check any possible match regardless if the stamps are a sequence or not
                     if matching_stamps_for_request:
diff --git a/celery/worker/request.py b/celery/worker/request.py
index 66581c09e45..7e8d2a8fe32 100644
--- a/celery/worker/request.py
+++ b/celery/worker/request.py
@@ -488,7 +488,9 @@ def revoked(self):
             for stamp in self.stamped_headers:
                 if stamp in revoked_stamps:
                     revoked_header = revoked_stamps[stamp]
-                    stamped_header = self._message.headers['stamps'][stamp]
+                    stamped_header = self.stamps.get(stamp)
+                    if stamped_header is None:
+                        continue
 
                     if isinstance(stamped_header, (list, tuple)):
                         for stamped_value in stamped_header:
@@ -502,7 +504,8 @@ def revoked(self):
                             stamped_header == revoked_header,  # When the header is a single set value
                         ])
                         revoking_header = {stamp: stamped_header}
-                    break
+                    if revoked_by_header:
+                        break
 
         if any((expired, revoked_by_id, revoked_by_header)):
             log_msg = 'Discarding revoked task: %s[%s]'
```

## 3. Test patch

```diff
diff --git a/t/unit/worker/test_control.py b/t/unit/worker/test_control.py
index 7a7bff5d819..435da65f4e0 100644
--- a/t/unit/worker/test_control.py
+++ b/t/unit/worker/test_control.py
@@ -1191,3 +1191,63 @@ def test_revoke_by_stamped_headers_terminates_matching_request(self):
         assert 'test-123' in worker_state.revoked_stamps.get('monitoring_id', [])
 
         worker_state.active_requests.clear()
+
+    def test_revoke_by_stamped_headers_handles_missing_stamp_value_with_terminate(self):
+        """Test that terminate=True handles missing stamped header values gracefully.
+
+        Regression test for case where a header is listed in stamped_headers
+        and flagged in revoked_stamps, but has no corresponding value in stamps.
+        This should not raise TypeError and should not terminate the task.
+        """
+        state = self.create_state()
+        state.consumer = Mock()
+
+        request = Mock()
+        request.id = 'task-with-missing-stamp'
+        # 'monitoring_id' is in stamps but its value is None
+        request.stamps = {'monitoring_id': None}
+        request.terminate = Mock()
+
+        worker_state.active_requests.add(request)
+
+        headers = {'monitoring_id': 'test-123'}
+
+        # Should not raise TypeError
+        with patch('celery.worker.control._signals.signum', return_value=15):
+            result = control.revoke_by_stamped_headers(state, headers, terminate=True)
+
+        # Task should not be terminated due to missing stamp value
+        request.terminate.assert_not_called()
+        # Should report that headers were not terminated
+        assert 'were not terminated' in result['ok']
+
+        worker_state.active_requests.clear()
+
+    def test_revoke_by_stamped_headers_terminate_checks_later_headers(self):
+        state = self.create_state()
+        state.consumer = Mock()
+
+        request = Mock()
+        request.id = 'task-with-one-missing-stamp'
+        request.stamps = {
+            'a': None,
+            'b': 'y',
+        }
+
+        worker_state.active_requests.add(request)
+
+        try:
+            with patch(
+                'celery.worker.control._signals.signum',
+                return_value=15,
+            ):
+                control.revoke_by_stamped_headers(
+                    state,
+                    {'a': 'x', 'b': 'y'},
+                    terminate=True,
+                )
+
+            request.terminate.assert_called_once()
+        finally:
+            worker_state.active_requests.clear()
+            worker_state.revoked_stamps.clear()
diff --git a/t/unit/worker/test_request.py b/t/unit/worker/test_request.py
index 2f39f1f3be9..092fdf1780c 100644
--- a/t/unit/worker/test_request.py
+++ b/t/unit/worker/test_request.py
@@ -987,6 +987,109 @@ def test_revoked_by_stamped_headers(self, header_to_revoke):
             assert job._already_revoked
             assert job.acknowledged
 
+    def _stamp(self, job, stamps):
+        job._message.headers['stamps'] = stamps
+        job._message.headers['stamped_headers'] = list(stamps)
+        job._request_dict['stamps'] = stamps
+        job._request_dict['stamped_headers'] = list(stamps)
+
+    def test_revoked_by_second_stamped_header(self):
+        """Test that revocation works when a later stamped header matches.
+
+        Regression test for issue where the loop broke unconditionally after
+        checking the first header in revoked_stamps, even if it didn't match.
+        """
+        revoked_stamps.clear()
+        try:
+            job = self.xRequest()
+            self._stamp(job, {'a': 'x', 'b': 'y'})
+            revoked_stamps.update({'a': ['other'], 'b': ['y']})
+            with self.assert_signal_called(
+                    task_revoked, sender=job.task, request=job._context,
+                    terminated=False, expired=False, signum=None):
+                assert job.revoked()
+                assert job._already_revoked
+                assert job.acknowledged
+        finally:
+            revoked_stamps.clear()
+
+    def test_not_revoked_when_no_stamped_header_matches(self):
+        """Test that task is not revoked when no stamped header matches."""
+        revoked_stamps.clear()
+        try:
+            job = self.xRequest()
+            self._stamp(job, {'a': 'x', 'b': 'y'})
+            revoked_stamps.update({'a': ['other'], 'b': ['nope']})
+            assert not job.revoked()
+            assert not job._already_revoked
+        finally:
+            revoked_stamps.clear()
+
+    def test_revoked_by_later_list_valued_stamped_header(self):
+        """Test that revocation works when a later list-valued stamped header matches."""
+        revoked_stamps.clear()
+        try:
+            job = self.xRequest()
+            self._stamp(job, {'a': 'x', 'b': ['y1', 'y2']})
+            revoked_stamps.update({'a': ['other'], 'b': ['y2']})
+            assert job.revoked()
+            assert job._already_revoked
+        finally:
+            revoked_stamps.clear()
+
+    def test_revoked_by_header_skips_unflagged_headers(self):
+        """Test that revocation works when only one header is flagged and it matches."""
+        revoked_stamps.clear()
+        try:
+            job = self.xRequest()
+            self._stamp(job, {'a': 'x', 'b': 'y'})
+            revoked_stamps.update({'b': ['y']})
+            assert job.revoked()
+        finally:
+            revoked_stamps.clear()
+
+    def test_revoked_by_header_handles_missing_stamp_value(self):
+        """Test that revocation handles missing stamped header values gracefully.
+
+        Regression test for case where a header is listed in stamped_headers
+        and flagged in revoked_stamps, but has no corresponding value in stamps.
+        This should not raise KeyError and should not revoke the task.
+        """
+        revoked_stamps.clear()
+        try:
+            job = self.xRequest()
+            # 'b' is in stamped_headers but not in stamps
+            job._message.headers['stamps'] = {'a': 'x'}
+            job._message.headers['stamped_headers'] = ['a', 'b']
+            job._request_dict['stamps'] = {'a': 'x'}
+            job._request_dict['stamped_headers'] = ['a', 'b']
+            revoked_stamps.update({'a': ['other'], 'b': ['y']})
+            # Should not raise KeyError
+            assert not job.revoked()
+            assert not job._already_revoked
+        finally:
+            revoked_stamps.clear()
+
+    def test_revoked_by_header_after_missing_stamp_value(self):
+        revoked_stamps.clear()
+        try:
+            job = self.xRequest()
+
+            job._message.headers['stamps'] = {'b': 'y'}
+            job._message.headers['stamped_headers'] = ['a', 'b']
+
+            job._request_dict['stamps'] = {'b': 'y'}
+            job._request_dict['stamped_headers'] = ['a', 'b']
+
+            revoked_stamps.update({
+                'a': ['x'],
+                'b': ['y'],
+            })
+
+            assert job.revoked()
+        finally:
+            revoked_stamps.clear()
+
     def test_execute_does_not_execute_revoked(self):
         job = self.xRequest()
         revoked.add(job.id)
```

## 4. FAIL_TO_PASS tests

- `t/unit/worker/test_control.py::test_ControlPanel::test_revoke_by_stamped_headers_handles_missing_stamp_value_with_terminate`
- `t/unit/worker/test_control.py::test_ControlPanel::test_revoke_by_stamped_headers_terminate_checks_later_headers`
- `t/unit/worker/test_request.py::test_Request::test_revoked_by_header_after_missing_stamp_value`
- `t/unit/worker/test_request.py::test_Request::test_revoked_by_later_list_valued_stamped_header`
- `t/unit/worker/test_request.py::test_Request::test_revoked_by_second_stamped_header`
