# celery__celery-10896

- repo: `celery/celery`, created: 2026-10-19, base_commit: `3611b8f05231`
- PR: https://github.com/celery/celery/pull/10896
- issue: https://github.com/celery/celery/issues/10893
- FAIL_TO_PASS: 15 tests, PASS_TO_PASS: 384 tests, collection_error: **no**

## 1. Issue (what the agent sees)

celery beat exits when a single schedule entry fails: solar CircumpolarError raises TypeError, impossible crontab raises RuntimeError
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
- [ ] I have tried reproducing the issue after downgrading
  and/or upgrading Celery and its dependencies.

## Related Issues and Possible Duplicates

#### Related Issues

- #9514: reported the same `TypeError` in the `CircumpolarError` branch of `solar`. It was closed as not planned because the template wasn't followed and the use case wasn't explained. This report fills both gaps (full template, real locations and dates, and the effect on a running `celery beat`). The code is unchanged on `main`.
- #10101: a different `solar` bug (wrong dusk elevation)

#### Possible Duplicates

- None. I searched for "CircumpolarError", "AlwaysUpError", "NeverUpError", "unable to rollover", "solar ephem.Date" and "beat crash invalid schedule".

## Environment & Settings

**Celery version**: 5.7.0rc1 (collider), `main` @ 0731c053b

<details>
<summary><b><code>celery report</code> Output:</b></summary>
<p>

```

software -> celery:5.7.0rc1 (collider) kombu:5.7.0rc1 py:3.12.13
            billiard:4.3.1 memory:N/A
platform -> system:Linux arch:64bit, ELF
            kernel version:6.8.0-138-generic imp:CPython
loader   -> celery.loaders.app.AppLoader
settings -> transport:memory results:disabled

broker_url: 'memory://:********@localhost//'
deprecated_settings: None
beat_schedule:
    'bad-entry': {   'schedule': <crontab: 0 0 30 2 * (m/h/dM/MY/d)>,
                     'task': 'beatapp.ping'},
    'healthy-every-10s': {'schedule': 10.0, 'task': 'beatapp.ping'}}

```

</p>
</details>

# Steps to Reproduce

## Required Dependencies

- **Minimal Python Version**: 3.12.13 (tested)
- **Minimal Celery Version**: 5.7.0rc1 (tested). The affected code has not changed in a long time; see #9514 (2025).
- **Minimal Kombu Version**: N/A (reproduces with the `memory://` transport)
- **Minimal Broker Version**: N/A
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
ephem==4.2.1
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

`ephem==4.2.1` is required for `solar` schedules.

</p>
</details>

## Minimally Reproducible Test Case

Two triggers, one root problem: if **any single** schedule entry raises in `is_due()`, the whole `celery beat` process exits, and **every** periodic task stops.

<details>
<p>

**1. Each trigger raises inside `Scheduler.tick()`**, even with a healthy entry next to it:

```python
from datetime import datetime, timezone
from unittest.mock import patch

from celery import Celery
from celery.beat import Scheduler
from celery.schedules import crontab, solar

cases = {
    'solar: astronomical dawn, London, mid-June': (
        solar('dawn_astronomical', 51.5074, -0.1278),
        datetime(2026, 6, 15, 12, tzinfo=timezone.utc)),
    'solar: nautical dusk, Stockholm, mid-June': (
        solar('dusk_nautical', 59.3293, 18.0686),
        datetime(2026, 6, 15, 12, tzinfo=timezone.utc)),
    'solar: sunrise, Tromso, mid-December': (
        solar('sunrise', 69.6492, 18.9553),
        datetime(2026, 12, 15, 12, tzinfo=timezone.utc)),
    'crontab: February 30': (
        crontab(minute=0, hour=0, day_of_month=30, month_of_year=2),
        datetime(2026, 1, 15, 12, tzinfo=timezone.utc)),
    'crontab: 31st of Apr/Jun/Sep/Nov': (
        crontab(minute=0, hour=0, day_of_month=31, month_of_year='4,6,9,11'),
        datetime(2026, 1, 15, 12, tzinfo=timezone.utc)),
}

for name, (schedule, now) in cases.items():
    app = Celery(set_as_current=False, broker='memory://')
    app.conf.beat_schedule = {
        'healthy-every-minute': {'task': 'x', 'schedule': crontab()},
        'bad-entry': {'task': 'y', 'schedule': schedule},
    }
    with patch.object(Celery, 'now', lambda self, now=now: now):
        try:
            Scheduler(app).tick()
            result = 'ok'
        except Exception as exc:
            result = f'{type(exc).__name__}: {exc}'
    print(f'{name:45} -> {result}')
```

**2. A real `celery beat` process exits** (`beatapp.py`). The solar entry fails *today* (October), with no clock patching:

```python
import os

from celery import Celery
from celery.schedules import crontab, solar

app = Celery('beatapp', broker='memory://')

bad = {
    'solar': solar('dawn_astronomical', -62.2, -58.9),  # King George Island, Antarctica
    'crontab': crontab(minute=0, hour=0, day_of_month=30, month_of_year=2),
}[os.environ['BAD']]

app.conf.beat_schedule = {
    'healthy-every-10s': {'task': 'beatapp.ping', 'schedule': 10.0},
    'bad-entry': {'task': 'beatapp.ping', 'schedule': bad},
}


@app.task
def ping():
    return 'pong'
```

```console
$ BAD=solar   celery -A beatapp beat -S celery.beat:Scheduler -l info; echo "exit code: $?"
$ BAD=crontab celery -A beatapp beat -S celery.beat:Scheduler -l info; echo "exit code: $?"
```

</p>
</details>

# Expected Behavior

- One entry whose next run can't be computed should be logged and skipped (or retried later). The other periodic tasks should keep running.
- `solar`: when the event doesn't happen on a given day (polar day/night, or astronomical/nautical twilight that never ends around the summer solstice), the entry should be **not due**. Beat should look for the next day on which the event actually happens.
- `crontab`: a spec that can never match (Feb 30, Apr 31, …) should be rejected with a `ValueError` when the `crontab` is created, not crash beat at runtime.

# Actual Behavior

Output of script 1:

```
solar: astronomical dawn, London, mid-June    -> TypeError: unsupported operand type(s) for +: 'ephem.Date' and 'datetime.timedelta'
solar: nautical dusk, Stockholm, mid-June     -> TypeError: unsupported operand type(s) for +: 'ephem.Date' and 'datetime.timedelta'
solar: sunrise, Tromso, mid-December          -> TypeError: unsupported operand type(s) for +: 'ephem.Date' and 'datetime.timedelta'
crontab: February 30                          -> RuntimeError: unable to rollover, time specification is probably invalid
crontab: 31st of Apr/Jun/Sep/Nov              -> RuntimeError: unable to rollover, time specification is probably invalid
```

With script 2, `celery beat` exits with **exit code 1** at startup in both cases, and **no task is ever sent, including the healthy 10s entry**:

```
beat: Starting...
beat raised exception <class 'TypeError'>: TypeError("unsupported operand type(s) for +: 'ephem.Date' and 'datetime.timedelta'")
Traceback (most recent call last):
  File "celery/schedules.py", line 859, in remaining_estimate
    next_utc = getattr(self.cal, self.method)(
  File "ephem/__init__.py", line 518, in _find_rise_or_set
    raise AlwaysUpError('%r is above the horizon at %s'
ephem.AlwaysUpError: 'Sun' is above the horizon at 2026/10/19 03:40:38

During handling of the above exception, another exception occurred:

Traceback (most recent call last):
  File "celery/apps/beat.py", line 119, in start_scheduler
    service.start()
  File "celery/beat.py", line 1045, in start
    interval = self.scheduler.tick()
  File "celery/beat.py", line 347, in tick
    self.populate_heap()
  File "celery/beat.py", line 321, in populate_heap
    is_due, next_call_delay = entry.is_due()
  File "celery/beat.py", line 169, in is_due
    return self.schedule.is_due(self.last_run_at)
  File "celery/schedules.py", line 889, in is_due
    rem_delta = self.remaining_estimate(last_run_at)
  File "celery/schedules.py", line 872, in remaining_estimate
    self.cal.next_antitransit(self.ephem.Sun()) +
TypeError: unsupported operand type(s) for +: 'ephem.Date' and 'datetime.timedelta'
```

The crontab case is the same, ending in `RuntimeError: unable to rollover, time specification is probably invalid`.

### Root cause

1. **`solar`**: the `CircumpolarError` branch can never succeed ([`celery/schedules.py` L868-L874](https://github.com/celery/celery/blob/0731c053b0e09f231363ec62988fded6c9846878/celery/schedules.py#L868-L874)):
   ```python
   except self.ephem.CircumpolarError:  # pragma: no cover
       next_utc = (
           self.cal.next_antitransit(self.ephem.Sun()) +
           timedelta(minutes=1)
       )
   ```
   `ephem.Date` is a float (days), so adding a `timedelta` raises `TypeError`. The branch is excluded from coverage, so no test exercises it.

   This is not just a polar edge case. Astronomical/nautical twilight doesn't end for weeks around the summer solstice at roughly 49–60° latitude (London, Paris, Berlin, Amsterdam, Stockholm …), so a `dawn_astronomical` entry takes beat down every summer in much of Europe.

   **The obvious one-line fix is not enough.** If you only change it to `ephem.Date(... + ephem.minute)`, the crash goes away, but the returned time is "1 minute after the next antitransit", which is *not* an occurrence of the event. Since the schedule always searches from `last_run_at`, the entry becomes due **every night**. With that one-line fix, a `solar('dawn_astronomical', 51.5074, -0.1278)` entry is due at 2026-06-15 02:00 UTC and again at 2026-06-16 02:00 UTC, although astronomical dawn never happens in London on those days.

2. **`crontab`**: `_expand_cronspec` validates each field on its own ([`celery/schedules.py` L482-L498](https://github.com/celery/celery/blob/0731c053b0e09f231363ec62988fded6c9846878/celery/schedules.py#L482-L498)). `crontab(day_of_month=30, month_of_year=2)` is therefore accepted, and only fails later in `roll_over()` with `RuntimeError('unable to rollover, ...')`.

3. **No fault isolation in beat**: `Scheduler.populate_heap()` ([L321](https://github.com/celery/celery/blob/0731c053b0e09f231363ec62988fded6c9846878/celery/beat.py#L321)) and `tick()` call `entry.is_due()` for every entry with no error handling. `Service.start()` ([L1045-L1053](https://github.com/celery/celery/blob/0731c053b0e09f231363ec62988fded6c9846878/celery/beat.py#L1045-L1053)) only catches `KeyboardInterrupt`/`SystemExit`. One bad entry therefore stops all periodic tasks. Users deploying a schedule change typically see beat crash-loop under their process supervisor.

### Suggested fix

I'm happy to send a PR, in three focused parts (they could be separate PRs if preferred):

1. **`solar`**: on `CircumpolarError`, move `start` to the next antitransit and retry `next_rising`/`next_setting`/`next_transit`, up to about one year of days. Return the first **real** occurrence of the event. If none is found within that window, return a long "check again" delay instead of a fake event time. Remove the `# pragma: no cover` and add tests for London/June, Stockholm/June and Tromsø/December.
2. **`crontab`**: in `crontab.__init__`, raise `ValueError` if no (month, day_of_month) pair in the spec is a valid date (allowing Feb 29), so the error shows up when the config is loaded.
3. **beat**: in `populate_heap()` and `tick()`, catch exceptions from a single entry's `is_due()`, log them with `logger.exception` (naming the entry), and reschedule that entry after `max_interval`, so one bad entry can't stop the others.

## 2. Gold patch

```diff
diff --git a/celery/beat.py b/celery/beat.py
index b3514b7003c..4f7c8aaebf1 100644
--- a/celery/beat.py
+++ b/celery/beat.py
@@ -303,6 +303,14 @@ def adjust(self, n, drift=-0.010):
     def is_due(self, entry):
         return entry.is_due()
 
+    def _is_due_failed(self, entry):
+        # One entry whose next run can't be calculated must not stop beat
+        # (and every other entry with it), so log it and try again later.
+        error('beat: Cannot calculate the next run of %r, '
+              'trying again in %s.', entry.name,
+              humanize_seconds(self.max_interval), exc_info=True)
+        return False, self.max_interval
+
     def _when(self, entry, next_time_to_run, mktime=timegm):
         """Return a utc timestamp, make sure heapq in correct order."""
         adjust = self.adjust
@@ -318,7 +326,10 @@ def populate_heap(self, event_t=event_t, heapify=heapq.heapify):
         priority = 5
         self._heap = []
         for entry in self.schedule.values():
-            is_due, next_call_delay = entry.is_due()
+            try:
+                is_due, next_call_delay = entry.is_due()
+            except Exception:  # pylint: disable=broad-except
+                is_due, next_call_delay = self._is_due_failed(entry)
             self._heap.append(event_t(
                 self._when(
                     entry,
@@ -357,7 +368,10 @@ def tick(self, event_t=event_t, min=min, heappop=heapq.heappop,
         if event[0] > now:
             return min(event[0] - now, max_interval)
 
-        is_due, next_time_to_run = self.is_due(entry)
+        try:
+            is_due, next_time_to_run = self.is_due(entry)
+        except Exception:  # pylint: disable=broad-except
+            is_due, next_time_to_run = self._is_due_failed(entry)
         if is_due:
             verify = heappop(H)
             if verify is event:
@@ -617,8 +631,13 @@ def _create_schedule(self):
         for _ in (1, 2):
             try:
                 self._store['entries']
-            except (KeyError, UnicodeDecodeError, TypeError, UnpicklingError):
-                # new schedule db
+            except (KeyError, UnicodeDecodeError, TypeError, UnpicklingError,
+                    ValueError) as exc:
+                # new schedule db, or the stored entries can't be loaded
+                # anymore (e.g. a crontab that is now invalid).
+                if isinstance(exc, ValueError):
+                    warning('DB Reset: Cannot load the stored entries, '
+                            'recreating them from beat_schedule: %r', exc)
                 try:
                     self._store['entries'] = {}
                 except (KeyError, UnicodeDecodeError, TypeError, UnpicklingError) + dbm.error as exc:
diff --git a/celery/schedules.py b/celery/schedules.py
index 3f8d59b63db..a5fd3492231 100644
--- a/celery/schedules.py
+++ b/celery/schedules.py
@@ -34,6 +34,17 @@
 int, str, or an iterable type. {type!r} was given.\
 """
 
+CRON_INVALID_DATE = """\
+Invalid crontab: day_of_month {day_of_month!r} never occurs in \
+month_of_year {month_of_year!r}.\
+"""
+
+# Number of days in each month, using the longest February (leap years).
+CRON_DAYS_IN_MONTH = {
+    1: 31, 2: 29, 3: 31, 4: 30, 5: 31, 6: 30,
+    7: 31, 8: 31, 9: 30, 10: 31, 11: 30, 12: 31,
+}
+
 CRON_REPR = """\
 <crontab: {0._orig_minute} {0._orig_hour} {0._orig_day_of_month} {0._orig_month_of_year} \
 {0._orig_day_of_week} (m/h/dM/MY/d)>\
@@ -416,6 +427,9 @@ class crontab(BaseSchedule):
     execution events.  Or, ``day_of_week`` is 1 and ``day_of_month``
     is '1-7,15-21' means every first and third Monday of every month
     present in ``month_of_year``.
+
+    :exc:`ValueError` is raised if none of the days in ``day_of_month``
+    occur in any month in ``month_of_year`` (e.g., the 30th of February).
     """
 
     def __init__(self, minute: Cronspec = '*', hour: Cronspec = '*', day_of_week: Cronspec = '*',
@@ -431,6 +445,13 @@ def __init__(self, minute: Cronspec = '*', hour: Cronspec = '*', day_of_week: Cr
         self.day_of_week = self._expand_cronspec(day_of_week, 7)
         self.day_of_month = self._expand_cronspec(day_of_month, 31, 1)
         self.month_of_year = self._expand_cronspec(month_of_year, 12, 1)
+        if not any(day <= CRON_DAYS_IN_MONTH[month]
+                   for month in self.month_of_year
+                   for day in self.day_of_month):
+            raise ValueError(CRON_INVALID_DATE.format(
+                day_of_month=self._orig_day_of_month,
+                month_of_year=self._orig_month_of_year,
+            ))
         super().__init__(**kwargs)
 
     @classmethod
@@ -803,6 +824,10 @@ class solar(BaseSchedule):
         'dusk_astronomical': True,
     }
 
+    #: How many days ahead to search for an event that doesn't happen
+    #: every day (see :meth:`_next_event`).
+    max_search_days = 366
+
     def __init__(self, event: str, lat: int | float, lon: int | float, **
                  kwargs: Any) -> None:
         try:
@@ -842,6 +867,31 @@ def __repr__(self) -> str:
             self.event, self.lat, self.lon,
         )
 
+    def _next_event(self, start: Any) -> Any:
+        """Return the first occurrence of the event after ``start``.
+
+        At high latitudes some events don't happen every day, e.g.
+        astronomical dawn in summer or sunrise during the polar night,
+        and :mod:`ephem` raises :exc:`~ephem.CircumpolarError` for them.
+        In that case the search continues from the next anti-transit
+        (one day later), for at most :attr:`max_search_days` days.
+
+        Returns:
+            ephem.Date: the time of the event, or, if it doesn't happen
+                within :attr:`max_search_days` days, the time at which
+                the search stopped, so the schedule is checked again then.
+        """
+        sun = self.ephem.Sun()
+        kwargs = {'use_center': True} if self.use_center else {}
+        for _ in range(self.max_search_days):
+            try:
+                return getattr(self.cal, self.method)(
+                    sun, start=start, **kwargs
+                )
+            except self.ephem.CircumpolarError:
+                start = self.cal.next_antitransit(sun, start=start)
+        return start
+
     def remaining_estimate(self, last_run_at: datetime) -> timedelta:
         """Return estimate of next time to run.
 
@@ -854,24 +904,7 @@ def remaining_estimate(self, last_run_at: datetime) -> timedelta:
         last_run_at = self.maybe_make_aware(last_run_at)
         last_run_at_utc = localize(last_run_at, timezone.utc)
         self.cal.date = last_run_at_utc
-        try:
-            if self.use_center:
-                next_utc = getattr(self.cal, self.method)(
-                    self.ephem.Sun(),
-                    start=last_run_at_utc, use_center=self.use_center
-                )
-            else:
-                next_utc = getattr(self.cal, self.method)(
-                    self.ephem.Sun(), start=last_run_at_utc
-                )
-
-        except self.ephem.CircumpolarError:  # pragma: no cover
-            # Sun won't rise/set today.  Check again tomorrow
-            # (specifically, after the next anti-transit).
-            next_utc = (
-                self.cal.next_antitransit(self.ephem.Sun()) +
-                timedelta(minutes=1)
-            )
+        next_utc = self._next_event(self.ephem.Date(last_run_at_utc))
         next = self.maybe_make_aware(next_utc.datetime())
         now = self.maybe_make_aware(self.now())
         delta = next - now
diff --git a/docs/userguide/periodic-tasks.rst b/docs/userguide/periodic-tasks.rst
index 0fa389d1b51..83d6ada5e7a 100644
--- a/docs/userguide/periodic-tasks.rst
+++ b/docs/userguide/periodic-tasks.rst
@@ -356,6 +356,13 @@ Some examples:
 
 See :class:`celery.schedules.crontab` for more documentation.
 
+.. versionchanged:: 5.7
+
+    A crontab whose ``day_of_month`` never occurs in its ``month_of_year``
+    (e.g., ``crontab(0, 0, day_of_month='30', month_of_year='2')``) now raises
+    :exc:`ValueError` when created. Previously it was accepted, and made
+    :program:`celery beat` exit when it tried to calculate the next run.
+
 .. _beat-solar:
 
 Solar schedules
@@ -453,12 +460,20 @@ Possible event types are:
 All solar events are calculated using UTC, and are therefore
 unaffected by your timezone setting.
 
-In polar regions, the sun may not rise or set every day. The scheduler
+In polar regions, the sun may not rise or set every day, and at high
+latitudes some twilight events don't happen for weeks around the summer
+solstice (e.g., astronomical dawn in London or Berlin). The scheduler
 is able to handle these cases (i.e., a ``sunrise`` event won't run on a day
-when the sun doesn't rise). The one exception is ``solar_noon``, which is
+when the sun doesn't rise, and will next run on the first day it does).
+The one exception is ``solar_noon``, which is
 formally defined as the moment the sun transits the celestial meridian,
 and will occur every day even if the sun is below the horizon.
 
+.. versionchanged:: 5.7
+
+    Previously, a solar event that didn't happen on a given day raised
+    :exc:`TypeError` and made :program:`celery beat` exit.
+
 Twilight is defined as the period between dawn and sunrise; and between
 sunset and dusk. You can schedule an event according to "twilight"
 depending on your definition of twilight (civil, nautical, or astronomical),
@@ -660,6 +675,20 @@ The default scheduler is the :class:`celery.beat.PersistentScheduler`,
 that simply keeps track of the last run times in a local :mod:`shelve`
 database file.
 
+.. versionchanged:: 5.7
+
+    If an entry's ``is_due()`` raises an exception, :program:`celery beat`
+    now logs the error with its traceback and tries that entry again after
+    ``max_interval``, while the other entries keep running. Previously the
+    exception made :program:`celery beat` exit. This also applies to
+    custom schedulers and schedule classes, e.g. one whose ``is_due()``
+    reads from a database that is temporarily unavailable.
+
+    If the schedule database contains entries that can no longer be loaded
+    (e.g. a crontab for the 30th of February, which is now rejected), a
+    warning is logged and the stored entries are recreated from
+    :setting:`beat_schedule`. The last run times of all entries are lost.
+
 There's also the :pypi:`django-celery-beat` extension that stores the schedule
 in the Django database, and presents a convenient admin interface to manage
 periodic tasks at runtime.
```

## 3. Test patch

```diff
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
```

## 4. FAIL_TO_PASS tests

- `t/unit/app/test_beat.py::test_PersistentScheduler::test_create_schedule_invalid_stored_crontab`
- `t/unit/app/test_beat.py::test_Scheduler::test_tick_survives_entry_failing_in_populate_heap`
- `t/unit/app/test_beat.py::test_Scheduler::test_tick_survives_entry_failing_when_due`
- `t/unit/app/test_schedules.py::test_crontab_is_due::test_crontab_spec_date_never_occurs[*-month_of_year5]`
- `t/unit/app/test_schedules.py::test_crontab_is_due::test_crontab_spec_date_never_occurs[30,31-feb]`
- `t/unit/app/test_schedules.py::test_crontab_is_due::test_crontab_spec_date_never_occurs[30-2]`
- `t/unit/app/test_schedules.py::test_crontab_is_due::test_crontab_spec_date_never_occurs[31-4,6,9,11]`
- `t/unit/app/test_schedules.py::test_crontab_is_due::test_crontab_spec_date_never_occurs[31-4]`
- `t/unit/app/test_schedules.py::test_crontab_is_due::test_crontab_spec_date_never_occurs[day_of_month4-*]`
- `t/unit/app/test_schedules.py::test_crontab_remaining_estimate::test_invalid_specification`
- `t/unit/app/test_schedules.py::test_solar::test_is_due_not_due_on_days_without_event`
- `t/unit/app/test_schedules.py::test_solar::test_remaining_estimate_event_never_happens`
- `t/unit/app/test_schedules.py::test_solar::test_remaining_estimate_skips_days_without_event[dawn_astronomical-51.5074--0.1278-last_run_at0-expected0]`
- `t/unit/app/test_schedules.py::test_solar::test_remaining_estimate_skips_days_without_event[dawn_nautical-59.3293-18.0686-last_run_at1-expected1]`
- `t/unit/app/test_schedules.py::test_solar::test_remaining_estimate_skips_days_without_event[sunrise-69.6492-18.9553-last_run_at2-expected2]`
