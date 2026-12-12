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

