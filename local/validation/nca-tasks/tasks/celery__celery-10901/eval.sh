#!/bin/bash
set -uxo pipefail
cd /testbed
git config --global --add safe.directory /testbed
git status
git -c core.fileMode=false diff 75ca8ccf5aa6976e437ae8e0ecfbb51d516385b1
git checkout 75ca8ccf5aa6976e437ae8e0ecfbb51d516385b1 -- t/unit/concurrency/test_prefork.py t/unit/worker/test_consumer.py t/unit/worker/test_loops.py
git apply -v - <<'EOF_NCA_TEST_PATCH_7f3a'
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
EOF_NCA_TEST_PATCH_7f3a
: '>>>>> Start Test Output'
pytest -rA --color=no -p no:cacheprovider --continue-on-collection-errors t/unit/concurrency/test_prefork.py t/unit/worker/test_consumer.py t/unit/worker/test_loops.py
: '>>>>> End Test Output'
git checkout 75ca8ccf5aa6976e437ae8e0ecfbb51d516385b1 -- t/unit/concurrency/test_prefork.py t/unit/worker/test_consumer.py t/unit/worker/test_loops.py
