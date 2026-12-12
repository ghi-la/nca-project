#!/bin/bash
set -uxo pipefail
cd /testbed
git config --global --add safe.directory /testbed
git status
git -c core.fileMode=false diff 3611b8f0523175d809a7d2e6c132d8c6c7e1c0c4
git checkout 3611b8f0523175d809a7d2e6c132d8c6c7e1c0c4 -- t/integration/test_beat.py t/unit/app/test_beat.py t/unit/app/test_schedules.py
git apply -v - <<'EOF_NCA_TEST_PATCH_7f3a'
diff --git a/t/integration/test_beat.py b/t/integration/test_beat.py
index ead4692365f..09c50735e27 100644
--- a/t/integration/test_beat.py
+++ b/t/integration/test_beat.py
@@ -284,6 +284,57 @@ def mutating_first_entry_is_due(_last_run_at):
         assert scheduler.schedule['first'].total_run_count == 0
 
 
+class test_beat_failing_entry:
+    @flaky
+    @pytest.mark.usefixtures('celery_session_worker')
+    def test_dispatches_other_entries_when_is_due_raises(self, app):
+        healthy_task_id = uuid4().hex
+        last_run = datetime(2022, 12, 5, 10, 20)
+        scheduler = beat.Scheduler(app=app, lazy=True)
+        failing = scheduler.add(
+            name='failing',
+            task=add.name,
+            args=(1, 2),
+            schedule=timedelta(seconds=1),
+            last_run_at=last_run,
+        )
+        healthy = scheduler.add(
+            name='healthy',
+            task=add.name,
+            args=(3, 4),
+            schedule=timedelta(seconds=1),
+            last_run_at=last_run,
+            options={'task_id': healthy_task_id},
+        )
+
+        def failing_is_due(_last_run_at):
+            # e.g. a schedule whose next run can't be calculated
+            raise TypeError('cannot calculate the next run')
+
+        failing.schedule.is_due = failing_is_due
+
+        # populate_heap() doesn't raise, and moves failing max_interval ahead
+        scheduler.populate_heap()
+        heap = {event[2].name: event[0] for event in scheduler._heap}
+        now = scheduler._when(failing, 0)
+        assert heap['failing'] > now + scheduler.max_interval - 1
+        assert heap['healthy'] <= now
+
+        # so populate_heap() doesn't run again and override our setup
+        scheduler.old_schedulers = scheduler.schedule
+        scheduler._heap = [
+            beat.event_t(now - 2, 5, failing),
+            beat.event_t(now - 1, 5, healthy),
+        ]
+        # tick() doesn't raise either: failing is moved back, and healthy is
+        # now the top, so tick() asks to be called again right away
+        assert scheduler.tick() == 0
+        # tick() returns 0 only when it dispatches a due task
+        assert scheduler.tick() == 0
+        assert app.AsyncResult(healthy_task_id).get(timeout=30) == 7
+        assert scheduler.schedule['failing'].total_run_count == 0
+
+
 class test_beat_remote_control:
     """A running beat must answer while it ticks, and stop when it wedges.
 
diff --git a/t/unit/app/test_beat.py b/t/unit/app/test_beat.py
index 339426db3ba..08b68e21e88 100644
--- a/t/unit/app/test_beat.py
+++ b/t/unit/app/test_beat.py
@@ -177,6 +177,15 @@ def is_due(self, last_run_at):
         return self._is_due, self._next_run_at
 
 
+class raising_schedule(mocked_schedule):
+
+    def __init__(self):
+        super().__init__(False, 1)
+
+    def is_due(self, last_run_at):
+        raise RuntimeError('cannot calculate next run')
+
+
 always_due = mocked_schedule(True, 1)
 always_pending = mocked_schedule(False, 1)
 always_pending_left_10_milliseconds = mocked_schedule(False, 0.01)
@@ -406,6 +415,35 @@ def test_due_tick_SchedulingError(self, error):
         assert scheduler.tick() == 0
         error.assert_called()
 
+    @patch('celery.beat.error')
+    def test_tick_survives_entry_failing_in_populate_heap(self, error):
+        scheduler = mScheduler(app=self.app)
+        scheduler.add(name='broken', task='c.broken',
+                      schedule=raising_schedule())
+        scheduler.add(name='healthy', task='c.healthy', schedule=always_due)
+        assert scheduler.tick() == 0
+        assert [s['name'] for s in scheduler.sent] == ['c.healthy']
+        error.assert_called()
+        assert 'broken' in error.call_args[0]
+        broken_event = next(
+            e for e in scheduler._heap if e[2].name == 'broken')
+        assert broken_event[0] == pytest.approx(scheduler._when(
+            broken_event[2], scheduler.max_interval), abs=1)
+
+    @patch('celery.beat.error')
+    def test_tick_survives_entry_failing_when_due(self, error):
+        scheduler = mScheduler(app=self.app)
+        broken = scheduler.add(name='broken', task='c.broken',
+                               schedule=raising_schedule())
+        # so populate_heap() doesn't run and override our setup
+        scheduler.old_schedulers = scheduler.schedule
+        scheduler._heap = [event_t(scheduler._when(broken, 0) - 1, 5, broken)]
+        assert scheduler.tick() == scheduler.adjust(scheduler.max_interval)
+        assert not scheduler.sent
+        error.assert_called()
+        assert scheduler._heap[0][0] == pytest.approx(
+            scheduler._when(broken, scheduler.max_interval), abs=1)
+
     def test_pending_tick(self):
         scheduler = mScheduler(app=self.app)
         scheduler.add(name='test_pending_tick',
@@ -1146,6 +1184,39 @@ def test_create_schedule_missing_entries(self):
         s._create_schedule()
         s._store.__setitem__.assert_called_with("entries", {})
 
+    def test_create_schedule_invalid_stored_crontab(self):
+        """
+        Test that entries stored by an older version, containing a crontab
+        that is now rejected (e.g. the 30th of February), are recreated
+        """
+        stored = crontab(day_of_month=28, month_of_year=2)
+        stored._orig_day_of_month = '30'
+        pickled_entries = pickle.dumps({'invalid': stored})
+        s = create_persistent_scheduler()[0](app=self.app, schedule_filename="schedule")
+        s._store = MagicMock()
+
+        # self._store['entries'] will throw a ValueError when unpickled
+        s._store.__getitem__.side_effect = lambda key: pickle.loads(pickled_entries)
+
+        with patch('celery.beat.warning') as warning:
+            s._create_schedule()
+        s._store.__setitem__.assert_called_with("entries", {})
+        warning.assert_called_once()
+        assert isinstance(warning.call_args[0][1], ValueError)
+
+    def test_create_schedule_missing_entries_not_logged(self):
+        """
+        Test that creating the entries of a new schedule db doesn't log a warning
+        """
+        s = create_persistent_scheduler()[0](app=self.app, schedule_filename="schedule")
+        s._store = MagicMock()
+        s._store.__getitem__.side_effect = KeyError('entries')
+
+        with patch('celery.beat.warning') as warning:
+            s._create_schedule()
+        s._store.__setitem__.assert_called_with("entries", {})
+        warning.assert_not_called()
+
     def test_setup_schedule(self):
         s = create_persistent_scheduler()[0](app=self.app,
                                              schedule_filename='schedule')
diff --git a/t/unit/app/test_schedules.py b/t/unit/app/test_schedules.py
index 0bd952fea67..faa0ab427b5 100644
--- a/t/unit/app/test_schedules.py
+++ b/t/unit/app/test_schedules.py
@@ -100,6 +100,50 @@ def test_event_uses_center(self):
                     f"{s.method} was called with 'use_center' which is not a "
                     "valid keyword for the function.")
 
+    @pytest.mark.parametrize('event,lat,lon,last_run_at,expected', [
+        # Astronomical twilight lasts all night in London around the
+        # summer solstice, so there is no astronomical dawn.
+        ('dawn_astronomical', 51.5074, -0.1278,
+         datetime(2026, 6, 15, tzinfo=timezone.utc),
+         datetime(2026, 7, 22, 0, 30, tzinfo=timezone.utc)),
+        # Same for nautical dawn in Stockholm.
+        ('dawn_nautical', 59.3293, 18.0686,
+         datetime(2026, 6, 15, tzinfo=timezone.utc),
+         datetime(2026, 7, 29, 23, 14, tzinfo=timezone.utc)),
+        # Polar night in Tromsø: the sun doesn't rise until mid-January.
+        ('sunrise', 69.6492, 18.9553,
+         datetime(2026, 12, 15, tzinfo=timezone.utc),
+         datetime(2027, 1, 15, 10, 34, tzinfo=timezone.utc)),
+    ])
+    def test_remaining_estimate_skips_days_without_event(
+            self, event, lat, lon, last_run_at, expected):
+        s = solar(event, lat, lon, app=self.app, nowfun=lambda: last_run_at)
+        next_run = last_run_at + s.remaining_estimate(last_run_at)
+        assert expected <= next_run < expected + timedelta(minutes=1)
+
+    def test_is_due_not_due_on_days_without_event(self):
+        # Before the fix, the entry was due every night in the summer.
+        s = solar('dawn_astronomical', 51.5074, -0.1278, app=self.app,
+                  nowfun=lambda: datetime(2026, 6, 16, 3,
+                                          tzinfo=timezone.utc))
+        state = s.is_due(datetime(2026, 6, 15, 2, tzinfo=timezone.utc))
+        assert not state.is_due
+        assert state.next > timedelta(days=30).total_seconds()
+
+    def test_remaining_estimate_event_never_happens(self):
+        last_run_at = datetime(2026, 6, 15, tzinfo=timezone.utc)
+        s = solar('dawn_astronomical', 51.5074, -0.1278, app=self.app,
+                  nowfun=lambda: last_run_at)
+        s.max_search_days = 3
+        s.cal = Mock(name='cal')
+        s.cal.next_rising.side_effect = s.ephem.CircumpolarError()
+        s.cal.next_antitransit.side_effect = (
+            lambda body, start: s.ephem.Date(start + 1)
+        )
+        rem = s.remaining_estimate(last_run_at)
+        assert s.cal.next_rising.call_count == 3
+        assert rem == timedelta(days=3)
+
 
 class test_solar_without_ephem:
 
@@ -847,13 +891,17 @@ def test_not_weekmonthdayyear(self):
         assert next == datetime(2010, 5, 29, 0, 5)
 
     def test_invalid_specification(self):
+        with pytest.raises(ValueError):
+            self.crontab(day_of_month=31, month_of_year=4)
+
+    def test_rollover_gives_up_on_invalid_date(self):
         # *** WARNING ***
         # This test triggers an infinite loop in case of a regression
+        c = self.crontab(day_of_month=30, month_of_year=4)
+        # bypass the validation done by the constructor
+        c.day_of_month = {31}
         with pytest.raises(RuntimeError):
-            self.next_occurrence(
-                self.crontab(day_of_month=31, month_of_year=4),
-                datetime(2010, 1, 28, 14, 30, 15),
-            )
+            self.next_occurrence(c, datetime(2010, 1, 28, 14, 30, 15))
 
     def test_leapyear(self):
         next = self.next_occurrence(
@@ -1098,6 +1146,28 @@ def test_crontab_spec_invalid_moy(self, month_of_year):
         with pytest.raises(ValueError):
             self.crontab(month_of_year=month_of_year)
 
+    @pytest.mark.parametrize('day_of_month,month_of_year', [
+        (30, 2),
+        ('30,31', 'feb'),
+        (31, 4),
+        (31, '4,6,9,11'),
+        ([], '*'),
+        ('*', []),
+    ])
+    def test_crontab_spec_date_never_occurs(self, day_of_month, month_of_year):
+        with pytest.raises(ValueError, match='never occurs'):
+            self.crontab(day_of_month=day_of_month,
+                         month_of_year=month_of_year)
+
+    @pytest.mark.parametrize('day_of_month,month_of_year', [
+        (29, 2),
+        ('30,31', '2,3'),
+        (31, '4-5'),
+        (31, '*'),
+    ])
+    def test_crontab_spec_date_occurs(self, day_of_month, month_of_year):
+        self.crontab(day_of_month=day_of_month, month_of_year=month_of_year)
+
     def seconds_almost_equal(self, a, b, precision):
         for index, skew in enumerate((+1, -1, 0)):
             try:
EOF_NCA_TEST_PATCH_7f3a
: '>>>>> Start Test Output'
pytest -rA --color=no -p no:cacheprovider --continue-on-collection-errors t/unit/app/test_beat.py t/unit/app/test_schedules.py
: '>>>>> End Test Output'
git checkout 3611b8f0523175d809a7d2e6c132d8c6c7e1c0c4 -- t/integration/test_beat.py t/unit/app/test_beat.py t/unit/app/test_schedules.py
