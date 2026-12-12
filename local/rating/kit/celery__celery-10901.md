# celery__celery-10901

- repo: `celery/celery`, created: 2026-10-20, base_commit: `75ca8ccf5aa6`
- PR: https://github.com/celery/celery/pull/10901
- issue: https://github.com/celery/celery/issues/10888
- FAIL_TO_PASS: 14 tests, PASS_TO_PASS: 257 tests, collection_error: **no**

## 1. Issue (what the agent sees)

5.7 regression: broker reconnect clears the shared worker timer, silently dropping soft/hard time limits of running tasks
<!--
Please fill this template entirely and do not erase parts of it.
We reserve the right to close without a response
bug reports which are incomplete.
-->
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
- [x] I have verified that the issue exists against the `main` branch of Celery.
- [x] I have included the contents of ``pip freeze`` in the issue.
- [x] I have included all the versions of all the external dependencies required
  to reproduce this bug.

## Optional Debugging Information
- [ ] I have tried reproducing the issue on more than one Python version
  and/or implementation.
- [ ] I have tried reproducing the issue on more than one message broker and/or
  result backend.
- [ ] I have tried reproducing the issue on more than one version of the message
  broker and/or result backend.
- [ ] I have tried reproducing the issue on more than one operating system.
- [ ] I have tried reproducing the issue on more than one workers pool.
- [ ] I have tried reproducing the issue with autoscaling, retries,
  ETA/Countdown & rate limits disabled.
- [x] I have tried reproducing the issue after downgrading
  and/or upgrading Celery and its dependencies.

## Related Issues and Possible Duplicates

#### Related Issues

- #10205 — worker stops consuming after broker connection reset (the problem #10218 fixed)
- #10218 — PR that added `hub.timer.clear()` to `asynloop`'s exception path (first released in v5.7.0a1)
- #7844 — user timers cancelled when the consumer closes (older code path, same class of problem)

#### Possible Duplicates

- None

## Environment & Settings

**Celery version**: 5.7.0rc1 (collider). The affected code is also in v5.7.0a1 and v5.7.0b1; 5.6.x is not affected.
Edit: I said 5.6.x wasn't affected, but #10218 was backported, so **5.6.3 is affected as well**. 5.6.2 is the last good release. 

<details>
<summary><b><code>celery report</code> Output:</b></summary>
<p>

```

software -> celery:5.7.0rc1 (collider) kombu:5.7.0rc1 py:3.12.13
            billiard:4.3.1 py-amqp:5.4.1
platform -> system:Linux arch:64bit, ELF
            kernel version:6.8.0-138-generic imp:CPython
loader   -> celery.loaders.default.Loader
settings -> transport:amqp results:disabled

deprecated_settings: None

```

</p>
</details>

# Steps to Reproduce

## Required Dependencies

- **Minimal Python Version**: 3.12.13 (tested)
- **Minimal Celery Version**: 5.7.0a1
- **Minimal Kombu Version**: 5.7.0rc1 (tested)
- **Minimal Broker Version**: any (Redis / RabbitMQ). Triggered by any connection error caught by `asynloop`
- **Minimal Result Backend Version**: N/A
- **Minimal OS and/or Kernel Version**: Linux 6.8 (tested)
- **Minimal Broker Client Version**: N/A
- **Minimal Result Backend Client Version**: N/A

### Python Packages

<details>
<summary><b><code>pip freeze</code> Output:</b></summary>
<p>

```
-e git+https://github.com/celery/celery@0731c053b#egg=celery  # 5.7.0rc1
amqp==5.4.1
billiard==4.3.1
click==8.5.0
click-didyoumean==0.3.1
click-plugins==1.1.1.2
click-repl==0.4.1
kombu==5.7.0rc1
packaging==26.3
prompt-toolkit==3.0.53
python-dateutil==2.9.0.post0
six==1.17.0
tzdata==2026.4
tzlocal==5.4.4
vine==5.1.0
wcwidth==0.9.2
```

</p>
</details>

### Other Dependencies

<details>
<p>
N/A
</p>
</details>

## Minimally Reproducible Test Case

This uses the real kombu `Hub`/`Timer`, the real `AsynPool` time-limit handlers and the real `asynloop` hitting a broker connection error. Only the pool object and the connection are mocked.

<details>
<p>

```python
import socket
import time
from unittest.mock import Mock

from kombu.asynchronous import Hub
from kombu.asynchronous.timer import Timer

from celery import bootsteps
from celery.concurrency.asynpool import AsynPool
from celery.worker.loops import asynloop

hub = Hub(Timer())

# AsynPool's own time-limit machinery, bound to a stub pool object
fired = []
pool = Mock(spec=AsynPool)
pool._cache = {'job-1': Mock(name='ApplyResult')}
pool.on_hard_timeout = lambda r: fired.append('HARD TIMEOUT -> kill child')
pool._on_hard_timeout = lambda job: AsynPool._on_hard_timeout(pool, job)
pool._on_soft_timeout = lambda *a: AsynPool._on_soft_timeout(pool, *a)
AsynPool._create_timelimit_handlers(pool, hub)
pool.on_timeout_set(Mock(_job='job-1'), None, 0.05)   # hard time limit = 50ms
print('timer entries before reconnect:', len(hub.timer.queue))

# Consumer event loop hits a broker connection error
obj = Mock(restart_count=1, event_dispatcher=None, connection=Mock())
conn = Mock(connection_errors=(socket.error,))
conn.get_heartbeat_interval.return_value = 0
conn.transport.driver_type = 'redis'


def broken_loop():
    raise socket.error('connection reset by broker')
    yield


hub.create_loop = broken_loop
try:
    asynloop(obj, conn, Mock(), Mock(state=bootsteps.RUN), hub,
             Mock(prev=1, value=1), None, None)
except socket.error as exc:
    print('asynloop raised:', exc, '-> consumer will reconnect')
print('timer entries after reconnect:', len(hub.timer.queue))

time.sleep(0.1)
for _ in range(3):        # drive the timer as the restarted event loop would
    hub.fire_timers(propagate=(Exception,))
print('hard time limit fired?', fired or 'NO - task can run forever')
```

</p>
</details>

# Expected Behavior

A task that is still executing in a pool child when the broker connection drops keeps its `soft_time_limit` / `time_limit`. By default `worker_cancel_long_running_tasks_on_connection_loss=False`, so such tasks deliberately keep running across the reconnect.

If you remove the `asynloop(...)` call from the script above, the hard limit fires as expected:

```
timer entries before reconnect: 1
hard time limit fired? ['HARD TIMEOUT -> kill child']
```

# Actual Behavior

```
timer entries before reconnect: 1
asynloop raised: connection reset by broker -> consumer will reconnect
timer entries after reconnect: 0
hard time limit fired? NO - task can run forever
```

### Root cause

`celery/worker/loops.py` (`asynloop`, exception path, added by #10218):

```python
        try:
            hub.timer.clear()
        except Exception as exc:  # pylint: disable=broad-except
            logger.exception(
                'Error clearing hub timer after event loop: %r', exc)
        raise
```

`hub.timer` is the **worker-wide** timer (`WorkController.timer`). It is shared with:

- **`AsynPool`'s per-job time limits** (`celery/concurrency/asynpool.py`, `_create_timelimit_handlers` / `on_timeout_set`). These timers are armed with `hub.call_later` only once, when the job is sent to a child process. Nothing re-arms them after the consumer restarts.
- **The prefork `verify_process_alive` timers**, plus any timers that custom bootsteps register on `worker.timer`.

The comment above the call says "Timers are re-registered by `register_with_event_loop`". That is true for the consumer/transport timers that #10218 targeted (e.g. `maybe_restore_messages`), but not for the pool's per-job timers.

### Impact

- Every task that is running when a broker connection error occurs (Redis restart, RabbitMQ failover, network blip, heartbeat miss) silently loses both its soft and hard time limit.
- Hung tasks are never killed. They hold pool slots indefinitely, and a few reconnects can starve the worker.
- It is a silent regression in the 5.7 pre-releases. Nothing is logged, and users rely on `time_limit` as a safety net.

### Suggested fix

Either of these would work. I'm happy to send a PR.

1. **Cancel only the consumer's own timers instead of clearing the shared timer.** Record the timer entries created during `consumer.register_with_event_loop` / `connection.transport.register_with_event_loop` (the entries #10218 was concerned with) and cancel just those on the error path.
2. **Re-arm pool time limits on re-registration.** In `AsynPool.register_with_event_loop`, for every job in `self._cache` that has been accepted, re-arm the soft and hard timers with the remaining time (`limit - (now - job._time_accepted)`).

Add a regression test asserting that pool time-limit entries survive `asynloop` raising a connection error.

## 2. Gold patch

```diff
diff --git a/celery/concurrency/asynpool.py b/celery/concurrency/asynpool.py
index 0bf701b177a..cb77e2ceb2e 100644
--- a/celery/concurrency/asynpool.py
+++ b/celery/concurrency/asynpool.py
@@ -624,7 +624,12 @@ def register_with_event_loop(self, hub):
     def _create_timelimit_handlers(self, hub):
         """Create handlers used to implement time limits."""
         call_later = hub.call_later
-        trefs = self._tref_for_id = WeakValueDictionary()
+        # Keep the existing mapping when registering again after a broker
+        # reconnect, so the time limits of tasks that are still running
+        # can still be cancelled when they finish.
+        trefs = getattr(self, '_tref_for_id', None)
+        if trefs is None:
+            trefs = self._tref_for_id = WeakValueDictionary()
 
         def on_timeout_set(R, soft, hard):
             if soft:
diff --git a/celery/worker/consumer/consumer.py b/celery/worker/consumer/consumer.py
index 0725e47e295..35952a0e1a3 100644
--- a/celery/worker/consumer/consumer.py
+++ b/celery/worker/consumer/consumer.py
@@ -159,6 +159,14 @@ class Consumer:
     #: as sending heartbeats.
     timer = None
 
+    #: Entries on the event loop timer before the consumer last started
+    #: connecting to the broker.
+    timer_entries_before_start = None
+
+    #: Entries the event loop registered on its timer for the current
+    #: connection, or :const:`None` if it has not registered them yet.
+    timer_entries_registered = None
+
     restart_count = -1  # first start is the same as a restart
 
     #: This flag will be turned off after the first failed
@@ -387,6 +395,13 @@ def start(self):
                 recoverable_errors = (self.connection_errors + self.channel_errors)
             else:
                 recoverable_errors = self.connection_errors
+            if self.hub is not None:
+                # Entries added to the timer from here on, by connecting
+                # and starting the event loop, belong to this connection
+                # (see :func:`celery.worker.loops.asynloop`).
+                self.timer_entries_before_start = loops._timer_entries(
+                    self.hub.timer)
+                self.timer_entries_registered = None
             try:
                 blueprint.start(self)
             except recoverable_errors as exc:
@@ -413,8 +428,31 @@ def start(self):
                     else:
                         self.on_connection_error_before_connected(exc)
                     self.on_close()
+                    self._cancel_connection_timer_entries()
                     blueprint.restart(self)
 
+    def _cancel_connection_timer_entries(self):
+        """Cancel the timer entries registered for the failed connection.
+
+        :func:`~celery.worker.loops.asynloop` records the entries it
+        registered for the connection.  If the connection failed before
+        that, e.g. in a bootstep that runs after the transport connected,
+        every entry added since the consumer started connecting belongs to
+        it: the event loop was not running, so nothing else added entries
+        in the meantime.  Without this, those entries would be part of the
+        next attempt's snapshot and never be cancelled.
+
+        Cancelling an entry twice is harmless, so this also runs after
+        :func:`~celery.worker.loops.asynloop` cancelled its own entries.
+        """
+        if self.hub is None or self.timer_entries_before_start is None:
+            return
+        entries = self.timer_entries_registered
+        if entries is None:
+            entries = (loops._timer_entries(self.hub.timer) -
+                       self.timer_entries_before_start)
+        loops._cancel_timer_entries(self.hub.timer, entries)
+
     def _get_connection_retry_type(self, is_connection_loss_on_startup):
         return ('broker_connection_retry_on_startup'
                 if (is_connection_loss_on_startup
@@ -555,10 +593,11 @@ def on_close(self):
         # entries (through self.timer.cancel(), not entry.cancel()
         # directly, since e.g. the Eventlet timer relies on that to catch
         # GreenletExit) so the callback can't fire after we've torn down
-        # this connection (the synloop error path doesn't clear the timer
-        # the way asynloop's hub.reset()/hub.timer.clear() does), then drop
-        # our copies since the broker may redeliver these tasks to another
-        # worker on reconnect.
+        # this connection (neither event loop cancels them: synloop's error
+        # path cancels nothing, and asynloop's only cancels the entries it
+        # registered for the connection, which doesn't include these), then
+        # drop our copies since the broker may redeliver these tasks to
+        # another worker on reconnect.
         for r in tuple(scheduled_requests):
             entry = r._eta_timer_entry
             if entry is not None and self.timer is not None:
diff --git a/celery/worker/loops.py b/celery/worker/loops.py
index c0c71dd8a81..ea32b1bbd1d 100644
--- a/celery/worker/loops.py
+++ b/celery/worker/loops.py
@@ -47,6 +47,21 @@ def tick(rate):
     return heartbeat_error
 
 
+def _timer_entries(timer):
+    return {scheduled.entry for scheduled in timer.queue}
+
+
+def _cancel_timer_entries(timer, entries):
+    # Cancel each entry on its own, so one that fails to cancel does not
+    # leave the remaining entries of the connection live.
+    for entry in entries:
+        try:
+            timer.cancel(entry)
+        except Exception as exc:  # pylint: disable=broad-except
+            logger.exception(
+                'Error cancelling hub timer entry %r: %r', entry, exc)
+
+
 def asynloop(obj, connection, consumer, blueprint, hub, qos,
              heartbeat, clock, hbrate=2.0):
     """Non-blocking event loop."""
@@ -56,6 +71,13 @@ def asynloop(obj, connection, consumer, blueprint, hub, qos,
 
     on_task_received = obj.create_task_handler()
 
+    # The consumer records the timer entries that existed before it started
+    # connecting, so that the entries registered by the transport when
+    # connecting are cancelled along with the ones registered below.
+    timer_entries_before = obj.timer_entries_before_start
+    if timer_entries_before is None:
+        timer_entries_before = _timer_entries(hub.timer)
+
     heartbeat_error = _enable_amqheartbeats(hub.timer, connection, rate=hbrate)
     dispatcher_heartbeat_error = [None]
     if obj.event_dispatcher:
@@ -65,6 +87,11 @@ def asynloop(obj, connection, consumer, blueprint, hub, qos,
     consumer.on_message = on_task_received
     obj.controller.register_with_event_loop(hub)
     obj.register_with_event_loop(hub)
+    registered_timer_entries = (
+        _timer_entries(hub.timer) - timer_entries_before)
+    # The consumer cancels these if the connection fails before the loop
+    # below is running (see :meth:`Consumer.start`).
+    obj.timer_entries_registered = registered_timer_entries
     consumer.consume()
     obj.on_ready()
 
@@ -106,12 +133,11 @@ def asynloop(obj, connection, consumer, blueprint, hub, qos,
     except Exception:
         # Reset the hub on error (e.g. connection loss) to clean up
         # stale file descriptors and callbacks from the old connection.
-        # Also clear the timer queue so that stale periodic entries added by
-        # register_with_event_loop (e.g. maybe_restore_messages) do not fire
-        # against the broken connection after reconnect and trigger another
-        # crash before the new connection is fully established.
-        # All hub timers are re-registered during blueprint.start() once this
-        # exception propagates and the consumer reconnects.
+        # Also cancel the timer entries registered while connecting and
+        # starting this loop, so that stale periodic entries (e.g.
+        # maybe_restore_messages) do not fire against the broken connection
+        # after reconnect and trigger another crash before the new
+        # connection is fully established.
         # We intentionally do NOT reset on normal exit (graceful shutdown)
         # so that timers (e.g. heartbeat) keep firing while the pool drains.
         # WorkerShutdown/WorkerTerminate extend SystemExit (not Exception)
@@ -121,18 +147,14 @@ def asynloop(obj, connection, consumer, blueprint, hub, qos,
         except Exception as exc:  # pylint: disable=broad-except
             logger.exception(
                 'Error cleaning up after event loop: %r', exc)
-        # Clear stale timer entries accumulated across reconnects (e.g.
-        # maybe_restore_messages registered via call_repeatedly). Without
-        # this, each reconnect appends a new entry; all of them fire during
-        # the reconnect window, raise again, and trigger another restart.
-        # Use a separate try/except so this always runs even if hub.reset()
-        # raised above. Timers are re-registered by register_with_event_loop
-        # when blueprint.start() is called after reconnect.
-        try:
-            hub.timer.clear()
-        except Exception as exc:  # pylint: disable=broad-except
-            logger.exception(
-                'Error clearing hub timer after event loop: %r', exc)
+        # These entries are registered again when the consumer reconnects
+        # and calls asynloop again; without cancelling them, each reconnect
+        # adds another copy.  The timer must not be cleared: it is shared
+        # with the rest of the worker, and other entries on it, such as the
+        # soft/hard time limits of tasks that keep running across the
+        # reconnect, are not registered again (#10888).
+        # This runs even if hub.reset() raised above.
+        _cancel_timer_entries(hub.timer, registered_timer_entries)
         raise
```

## 3. Test patch

```diff
diff --git a/t/unit/concurrency/test_prefork.py b/t/unit/concurrency/test_prefork.py
index b3fc97229ea..bb06acd6791 100644
--- a/t/unit/concurrency/test_prefork.py
+++ b/t/unit/concurrency/test_prefork.py
@@ -716,6 +716,26 @@ def test_register_with_event_loop__no_on_tick_dupes(self):
         pool.register_with_event_loop(hub)
         hub.on_tick.add.assert_called_once()
 
+    def test_create_timelimit_handlers_keeps_trefs_on_reregister(self):
+        """Time limits armed before the pool registers with the event loop
+        again (e.g. after a broker reconnect) can still be cancelled when
+        the task finishes (#10888).
+        """
+        pool = Mock(spec=asynpool.AsynPool)
+        hub = Hub()
+        try:
+            asynpool.AsynPool._create_timelimit_handlers(pool, hub)
+            pool.on_timeout_set(Mock(_job='job-1'), None, 60)
+            tref = pool._tref_for_id['job-1']
+
+            asynpool.AsynPool._create_timelimit_handlers(pool, hub)
+            assert pool._tref_for_id['job-1'] is tref
+            pool.on_timeout_cancel(Mock(_job='job-1'))
+            assert tref.canceled
+            assert 'job-1' not in pool._tref_for_id
+        finally:
+            hub.close()
+
     @t.skip.if_pypy
     @patch('billiard.pool.Pool._create_worker_process')
     def test_before_create_process_signal(self, create_process):
diff --git a/t/unit/worker/test_consumer.py b/t/unit/worker/test_consumer.py
index 2da24c880d3..826803b0009 100644
--- a/t/unit/worker/test_consumer.py
+++ b/t/unit/worker/test_consumer.py
@@ -11,6 +11,7 @@
 from billiard.exceptions import RestartFreqExceeded
 from kombu import Queue
 from kombu.asynchronous import Hub
+from kombu.asynchronous.timer import Timer
 
 from celery import bootsteps
 from celery.contrib.testing.mocks import ContextMock
@@ -77,6 +78,8 @@ def get_consumer(self, no_hub=False, **kwargs):
             **kwargs
         )
         consumer.blueprint = Mock(name='blueprint')
+        if consumer.hub is not None:
+            consumer.hub.timer.queue = []
         consumer.pool.num_processes = 2
         consumer._restart_state = Mock(name='_restart_state')
         consumer.connection = _amqp_connection()
@@ -484,6 +487,94 @@ def se(*args, **kwargs):
             c.start()
             sleep.assert_called_with(1)
 
+    def test_records_timer_entries_before_start(self):
+        # asynloop cancels the timer entries added after this point when the
+        # connection is lost, e.g. the periodic entries the transport
+        # registers when connecting (#10888).
+        c = self.get_consumer()
+        worker_entry = Mock(name='worker_entry')
+        c.hub.timer.queue = [Mock(entry=worker_entry)]
+
+        def bp_start(*args, **kwargs):
+            assert c.timer_entries_before_start == {worker_entry}
+            c.hub.timer.queue.append(Mock(entry=Mock(name='transport')))
+            c.blueprint.state = CLOSE
+
+        c.blueprint.start.side_effect = bp_start
+        with patch('celery.worker.consumer.consumer.sleep'):
+            c.start()
+        c.blueprint.start.assert_called_once_with(c)
+
+    def test_no_timer_entries_recorded_without_hub(self):
+        c = self.get_consumer(no_hub=True)
+
+        def bp_start(*args, **kwargs):
+            c.blueprint.state = CLOSE
+
+        c.blueprint.start.side_effect = bp_start
+        with patch('celery.worker.consumer.consumer.sleep'):
+            c.start()
+        assert c.timer_entries_before_start is None
+
+    def _restart_once_with_real_timer(self, c):
+        c.app.conf['broker_connection_retry'] = True
+        c.app.conf['broker_connection_retry_on_startup'] = True
+        c.hub.timer = Timer()
+        # stops test from running indefinitely in the while loop
+        c.blueprint.restart.side_effect = self._closer(c)
+
+    def test_cancels_timer_entries_when_connection_fails_before_loop(self):
+        # The connection can fail after the transport registered its timer
+        # entries but before asynloop records them, e.g. in a later
+        # bootstep.  These entries must still be cancelled: otherwise they
+        # are part of the next attempt's snapshot and are never cancelled.
+        c = self.get_consumer()
+        self._restart_once_with_real_timer(c)
+        worker_entry = c.hub.timer.call_repeatedly(5, Mock())
+        transport_entries = []
+
+        def bp_start(*args, **kwargs):
+            transport_entries.append(c.hub.timer.call_repeatedly(10, Mock()))
+            raise OSError('connection lost')
+
+        c.blueprint.start.side_effect = bp_start
+        c.start()
+        c.blueprint.restart.assert_called_once_with(c)
+        assert transport_entries[0].canceled
+        assert not worker_entry.canceled
+
+    def test_cancels_only_loop_entries_once_the_loop_started(self):
+        # Once asynloop has recorded the entries it registered for the
+        # connection, entries added while it ran (e.g. the time limits of
+        # tasks that keep running across the reconnect) must survive.
+        c = self.get_consumer()
+        self._restart_once_with_real_timer(c)
+        loop_entries, time_limits = [], []
+
+        def bp_start(*args, **kwargs):
+            loop_entry = c.hub.timer.call_repeatedly(10, Mock())
+            c.timer_entries_registered = {loop_entry}
+            loop_entries.append(loop_entry)
+            time_limits.append(c.hub.timer.call_after(60, Mock()))
+            raise OSError('connection lost')
+
+        c.blueprint.start.side_effect = bp_start
+        c.start()
+        assert loop_entries[0].canceled
+        assert not time_limits[0].canceled
+
+    def test_timer_entries_registered_reset_before_each_attempt(self):
+        c = self.get_consumer()
+        c.timer_entries_registered = {Mock(name='previous_connection')}
+
+        def bp_start(*args, **kwargs):
+            assert c.timer_entries_registered is None
+            c.blueprint.state = CLOSE
+
+        c.blueprint.start.side_effect = bp_start
+        with patch('celery.worker.consumer.consumer.sleep'):
+            c.start()
+
     def test_do_not_restart_when_closed(self):
         c = self.get_consumer()
 
diff --git a/t/unit/worker/test_loops.py b/t/unit/worker/test_loops.py
index ac9b80f1ca7..3c4a755c0a9 100644
--- a/t/unit/worker/test_loops.py
+++ b/t/unit/worker/test_loops.py
@@ -5,6 +5,7 @@
 
 import pytest
 from kombu.asynchronous import ERR, READ, WRITE, Hub
+from kombu.asynchronous.timer import Timer
 from kombu.exceptions import DecodeError
 
 from celery.bootsteps import CLOSE, RUN
@@ -66,6 +67,8 @@ def __init__(self, app, heartbeat=None, on_task_message=None,
         self.hub.readers = {}
         self.hub.timer = Mock(name='hub.timer')
         self.hub.timer._queue = [Mock()]
+        self.hub.timer.queue = []
+        self.obj.timer_entries_before_start = None
         self.hub.fire_timers = Mock(name='hub.fire_timers')
         self.hub.fire_timers.return_value = 1.7
         self.hub.poller = Mock(name='hub.poller')
@@ -504,34 +507,96 @@ def test_hub_reset_on_connection_error(self):
             asynloop(*x.args)
         x.hub.reset.assert_called_once()
 
-    def test_hub_timer_cleared_on_connection_error(self):
-        # Stale timer entries (e.g. maybe_restore_messages) must be cleared
-        # when the event loop exits due to a connection error.  Without this,
-        # entries accumulated across reconnects can fire against the broken
-        # connection and crash the loop again before the new connection is
-        # fully established, causing a rapid restart loop.
-        x = X(self.app)
+    def _with_real_timer(self, x):
+        # Use a real timer, and register a periodic entry with the event loop
+        # the way the transport does (e.g. maybe_restore_messages).
+        x.hub.timer = Timer()
+        x.loop_entries = []
+
+        def register_with_event_loop(hub):
+            x.loop_entries.append(hub.timer.call_repeatedly(10, Mock()))
+        x.obj.register_with_event_loop.side_effect = register_with_event_loop
+        return x
+
+    def _error_after_first_poll(self, x):
         x.hub.readers = {6: Mock()}
-        x.hub.timer._queue = [1]
         x.hub.reset = Mock(name='hub.reset()')
         x.close_then_error(x.hub.poller.poll)
         x.hub.fire_timers.return_value = 33.37
         x.hub.poller.poll.return_value = []
+        return x
+
+    def _queued(self, timer):
+        return [scheduled.entry for scheduled in timer.queue]
+
+    def test_hub_timer_entries_cancelled_on_connection_error(self):
+        # Stale timer entries (e.g. maybe_restore_messages) must be cancelled
+        # when the event loop exits due to a connection error.  Without this,
+        # entries accumulated across reconnects can fire against the broken
+        # connection and crash the loop again before the new connection is
+        # fully established, causing a rapid restart loop.
+        x = self._error_after_first_poll(self._with_real_timer(X(self.app)))
+        with pytest.raises(socket.error):
+            asynloop(*x.args)
+        assert x.loop_entries
+        assert all(entry.canceled for entry in x.loop_entries)
+
+    def test_hub_timer_entries_cancelled_across_reconnects(self):
+        x = self._error_after_first_poll(self._with_real_timer(X(self.app)))
+        for _ in range(3):
+            x.blueprint.state = RUN
+            with pytest.raises(socket.error):
+                asynloop(*x.args)
+        assert len(x.loop_entries) == 3
+        assert all(entry.canceled for entry in x.loop_entries)
+
+    def test_hub_timer_entries_registered_when_connecting_cancelled(self):
+        # The transport registers its periodic entries when the consumer
+        # connects, before asynloop is called.  The consumer records the
+        # timer entries before it starts connecting, so these are cancelled
+        # as well.
+        x = self._error_after_first_poll(self._with_real_timer(X(self.app)))
+        worker_entry = x.hub.timer.call_repeatedly(5, Mock())
+        x.obj.timer_entries_before_start = {worker_entry}
+        transport_entry = x.hub.timer.call_repeatedly(10, Mock())
+        with pytest.raises(socket.error):
+            asynloop(*x.args)
+        assert transport_entry.canceled
+        assert not worker_entry.canceled
+
+    def test_hub_timer_keeps_other_entries_on_connection_error(self):
+        # The timer is shared with the rest of the worker: e.g. the
+        # soft/hard time limits of tasks that keep running across the
+        # reconnect are not registered again, so they must survive (#10888).
+        x = self._error_after_first_poll(self._with_real_timer(X(self.app)))
+        existing = x.hub.timer.call_after(60, Mock())
+        added_while_running = []
+
+        def fire_timers(propagate=()):
+            if not added_while_running:
+                added_while_running.append(
+                    x.hub.timer.call_after(60, Mock()))
+            return 33.37
+        x.hub.fire_timers.side_effect = fire_timers
         with pytest.raises(socket.error):
             asynloop(*x.args)
-        x.hub.timer.clear.assert_called_once()
+        assert added_while_running
+        for entry in (existing, *added_while_running):
+            assert not entry.canceled
+            assert entry in self._queued(x.hub.timer)
 
-    def test_hub_timer_not_cleared_on_graceful_shutdown(self):
-        # On graceful shutdown the timer queue must be left intact so that
+    def test_hub_timer_entries_kept_on_graceful_shutdown(self):
+        # On graceful shutdown the timer entries must be left intact so that
         # periodic timers (e.g. heartbeat) keep firing while the pool drains.
-        x = X(self.app)
+        x = self._with_real_timer(X(self.app))
         x.hub.reset = Mock(name='hub.reset()')
         x.hub.on_tick.add(x.closer(mod=2))
         asynloop(*x.args)
-        x.hub.timer.clear.assert_not_called()
+        assert x.loop_entries
+        assert not any(entry.canceled for entry in x.loop_entries)
 
-    def test_hub_timer_not_cleared_on_worker_shutdown(self):
-        x = X(self.app)
+    def test_hub_timer_entries_kept_on_worker_shutdown(self):
+        x = self._with_real_timer(X(self.app))
         x.hub.reset = Mock(name='hub.reset()')
         state.should_stop = 303
         try:
@@ -539,10 +604,10 @@ def test_hub_timer_not_cleared_on_worker_shutdown(self):
                 asynloop(*x.args)
         finally:
             state.should_stop = None
-        x.hub.timer.clear.assert_not_called()
+        assert not any(entry.canceled for entry in x.loop_entries)
 
-    def test_hub_timer_not_cleared_on_worker_terminate(self):
-        x = X(self.app)
+    def test_hub_timer_entries_kept_on_worker_terminate(self):
+        x = self._with_real_timer(X(self.app))
         x.hub.reset = Mock(name='hub.reset()')
         state.should_terminate = True
         try:
@@ -550,40 +615,59 @@ def test_hub_timer_not_cleared_on_worker_terminate(self):
                 asynloop(*x.args)
         finally:
             state.should_terminate = None
-        x.hub.timer.clear.assert_not_called()
-
-    def test_hub_timer_clear_error_still_reraises_original(self):
-        # If hub.timer.clear() itself raises, the original connection error
-        # must still be propagated, not the cleanup error.
-        x = X(self.app)
-        x.hub.readers = {6: Mock()}
-        x.hub.timer._queue = [1]
-        x.hub.reset = Mock(name='hub.reset()')
-        x.hub.timer.clear = Mock(
-            name='hub.timer.clear()', side_effect=RuntimeError('clear failed')
+        assert not any(entry.canceled for entry in x.loop_entries)
+
+    def test_hub_timer_cancel_error_still_reraises_original(self):
+        # If cancelling the timer entries raises, the original connection
+        # error must still be propagated, not the cleanup error.
+        x = self._error_after_first_poll(self._with_real_timer(X(self.app)))
+        x.hub.timer.cancel = Mock(
+            name='hub.timer.cancel()', side_effect=RuntimeError('cancel failed')
         )
-        x.close_then_error(x.hub.poller.poll)
-        x.hub.fire_timers.return_value = 33.37
-        x.hub.poller.poll.return_value = []
         with pytest.raises(socket.error):
             asynloop(*x.args)
-        x.hub.timer.clear.assert_called_once()
+        x.hub.timer.cancel.assert_called_once()
+
+    def test_hub_timer_cancel_error_does_not_skip_other_entries(self):
+        # A failure to cancel one entry must not leave the connection's
+        # other entries live.
+        x = self._error_after_first_poll(self._with_real_timer(X(self.app)))
+
+        def register_with_event_loop(hub):
+            x.loop_entries.append(hub.timer.call_repeatedly(10, Mock()))
+            x.loop_entries.append(hub.timer.call_repeatedly(20, Mock()))
+        x.obj.register_with_event_loop.side_effect = register_with_event_loop
+        cancel, attempted = x.hub.timer.cancel, []
+
+        def cancel_failing_once(entry):
+            attempted.append(entry)
+            if len(attempted) == 1:
+                raise RuntimeError('cancel failed')
+            return cancel(entry)
+        x.hub.timer.cancel = cancel_failing_once
+        with pytest.raises(socket.error):
+            asynloop(*x.args)
+        assert sorted(attempted, key=id) == sorted(x.loop_entries, key=id)
+        assert sum(entry.canceled for entry in x.loop_entries) == 1
 
-    def test_hub_timer_cleared_even_when_reset_raises(self):
-        # hub.timer.clear() must still be called even if hub.reset() raises.
-        # The two cleanup calls are in separate try/except blocks so that a
-        # failure in hub.reset() does not prevent stale timer entries from
-        # being discarded, avoiding stale timers persisting after a reset error.
-        x = X(self.app)
-        x.hub.readers = {6: Mock()}
-        x.hub.timer._queue = [1]
-        x.hub.reset = Mock(name='hub.reset()', side_effect=RuntimeError('reset failed'))
-        x.close_then_error(x.hub.poller.poll)
-        x.hub.fire_timers.return_value = 33.37
-        x.hub.poller.poll.return_value = []
+    def test_registered_timer_entries_recorded_on_consumer(self):
+        # The consumer cancels these if the connection fails before the
+        # loop is running (see Consumer._cancel_connection_timer_entries).
+        x = self._with_real_timer(X(self.app))
+        x.hub.on_tick.add(x.closer(mod=2))
+        asynloop(*x.args)
+        assert x.obj.timer_entries_registered == set(x.loop_entries)
+
+    def test_hub_timer_entries_cancelled_even_when_reset_raises(self):
+        # The timer entries must still be cancelled even if hub.reset()
+        # raises.  The two cleanup steps are in separate try/except blocks so
+        # that a failure in hub.reset() does not prevent stale timer entries
+        # from being discarded.
+        x = self._error_after_first_poll(self._with_real_timer(X(self.app)))
+        x.hub.reset.side_effect = RuntimeError('reset failed')
         with pytest.raises(socket.error):
             asynloop(*x.args)
-        x.hub.timer.clear.assert_called_once()
+        assert all(entry.canceled for entry in x.loop_entries)
 
     def test_hub_not_reset_on_graceful_shutdown(self):
         x = X(self.app)
```

## 4. FAIL_TO_PASS tests

- `t/unit/concurrency/test_prefork.py::test_AsynPool::test_create_timelimit_handlers_keeps_trefs_on_reregister`
- `t/unit/worker/test_consumer.py::test_Consumer::test_cancels_only_loop_entries_once_the_loop_started`
- `t/unit/worker/test_consumer.py::test_Consumer::test_cancels_timer_entries_when_connection_fails_before_loop`
- `t/unit/worker/test_consumer.py::test_Consumer::test_no_timer_entries_recorded_without_hub`
- `t/unit/worker/test_consumer.py::test_Consumer::test_records_timer_entries_before_start`
- `t/unit/worker/test_consumer.py::test_Consumer::test_timer_entries_registered_reset_before_each_attempt`
- `t/unit/worker/test_loops.py::test_asynloop::test_hub_timer_cancel_error_does_not_skip_other_entries`
- `t/unit/worker/test_loops.py::test_asynloop::test_hub_timer_cancel_error_still_reraises_original`
- `t/unit/worker/test_loops.py::test_asynloop::test_hub_timer_entries_cancelled_across_reconnects`
- `t/unit/worker/test_loops.py::test_asynloop::test_hub_timer_entries_cancelled_even_when_reset_raises`
- `t/unit/worker/test_loops.py::test_asynloop::test_hub_timer_entries_cancelled_on_connection_error`
- `t/unit/worker/test_loops.py::test_asynloop::test_hub_timer_entries_registered_when_connecting_cancelled`
- `t/unit/worker/test_loops.py::test_asynloop::test_hub_timer_keeps_other_entries_on_connection_error`
- `t/unit/worker/test_loops.py::test_asynloop::test_registered_timer_entries_recorded_on_consumer`
