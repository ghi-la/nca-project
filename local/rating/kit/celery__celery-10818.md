# celery__celery-10818

- repo: `celery/celery`, created: 2026-10-07, base_commit: `c09b6ff37bad`
- PR: https://github.com/celery/celery/pull/10818
- issue: https://github.com/celery/celery/issues/10817
- FAIL_TO_PASS: 47 tests, PASS_TO_PASS: 332 tests, collection_error: **no**

## 1. Issue (what the agent sees)

Celery Beat: daily relative schedules become immediately due across DST fall-back


<!--
Please fill this template entirely and do not erase parts of it.
We reserve the right to close without a response
bug reports which are incomplete.
-->
# Checklist
<!--
To check an item on the list replace [ ] with [x].
-->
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

Discussion posting and pytest-celery reproduction have not been performed.
The standalone test below exercises the scheduling calculation directly;
no running broker, backend, worker, or Beat process is required.

## Mandatory Debugging Information

- [x] I have included the output of ``celery -A proj report`` in the issue.
    (if you are not able to do this, then at least specify the Celery
     version affected).
- [x] I have verified that the issue exists against the `main` branch of Celery.
- [x] I have included the contents of ``pip freeze`` in the issue.
- [x] I have included all the versions of all the external dependencies required
  to reproduce this bug.

## Optional Debugging Information
<!--
Try some of the below if you think they are relevant.
It will help us figure out the scope of the bug and how many users it affects.
-->
- [x] I have tried reproducing the issue on more than one Python version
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
<!--
Please make sure to search and mention any related issues
or possible duplicates to this issue as requested by the checklist above.

This may or may not include issues in other repositories that the Celery project
maintains or other repositories that are dependencies of Celery.

If you don't know how to mention issues, please refer to Github's documentation
on the subject: https://help.github.com/en/articles/autolinked-references-and-urls#issues-and-pull-requests
-->

#### Related Issues

- [PR #10769](https://github.com/celery/celery/pull/10769) introduced elapsed-time
  interval addition. Combining that addition with daily relative rounding
  causes this regression. The [review](https://github.com/celery/celery/pull/10769#pullrequestreview-5406888408)
  also raised concerns about `relative=True` and `delta_resolution()`.
- [PR #10813](https://github.com/celery/celery/pull/10813) addresses elapsed-time
  subtraction for ETA/countdown and expiry; it does not fix this Beat deadline
  calculation.
- [Issue #6438](https://github.com/celery/celery/issues/6438) concerns interval
  scheduling at DST fall-back and was addressed by #10769.
- [PR #4403](https://github.com/celery/celery/pull/4403) and
  [issue #1604](https://github.com/celery/celery/issues/1604) concern DST/crontab
  behavior rather than this daily interval regression.
- [PR #7901](https://github.com/celery/celery/pull/7901) is an earlier DST-related
  scheduling proposal; [#7125](https://github.com/celery/celery/pull/7125)
  discusses a broader next-scheduled-time API.

#### Possible Duplicates

- No exact issue, PR, or discussion was found for this regression in the
  repository searches. Related DST reports are listed above.

## Environment & Settings
<!-- Include the contents of celery --version below -->
**Celery version**: `5.7.0b1`, imported from the unchanged `main` source at
[`71d1b8f89d50694ad2774ee2dcf3204dd2ae5272`](https://github.com/celery/celery/commit/71d1b8f89d50694ad2774ee2dcf3204dd2ae5272).

Reproduced on CPython 3.12.3 and 3.11.16, on Linux/WSL2.
The affected `celery/utils/time.py` blob is
`e54b29b5d6b7dfff6f75f41473d9f460ed8ffd66`.

The environment's installed distribution metadata reports `celery==5.6.3`
in `pip freeze`. The reproduction explicitly imports the unchanged main
checkout through `PYTHONPATH`; `celery.__version__` and the report below
therefore show the source version, `5.7.0b1`.

The configuration used by `celery -A proj report` is:

```python
from celery import Celery

app = Celery('dst_repro', broker='memory://', backend='cache+memory://')
app.conf.timezone = 'America/New_York'
```
<!-- Include the output of celery -A proj report below -->
<details>
<summary><b><code>celery report</code> Output:</b></summary>
<p>

```text
software -> celery:5.7.0b1 (collider) kombu:5.7.0a1 py:3.12.3
            billiard:4.3.0 memory:N/A
platform -> system:Linux arch:64bit, ELF
            kernel version:6.18.40.1-microsoft-standard-WSL2 imp:CPython
loader   -> celery.loaders.app.AppLoader
settings -> transport:memory results:cache+memory://

broker_url: 'memory://:********@localhost//'
result_backend: 'cache+memory://'
deprecated_settings: None
timezone: 'America/New_York'
```

</p>
</details>

# Steps to Reproduce

1. Use the unchanged Celery main revision linked above. The local fix is not
   required for reproduction.
2. Save the minimally reproducible test below as `repro.py` outside the checkout.
3. Run `PYTHONPATH=/path/to/unchanged-celery-checkout python repro.py` with
   Celery's dependencies installed.
4. Observe a negative remaining duration and `is_due=True`, despite the
   previous run occurring at the current time.

The example fixes the clock explicitly; do not change the system clock.

## Required Dependencies
<!-- Please fill the required dependencies to reproduce this issue -->
- **Minimal Python Version**: Unknown; reproduced on CPython 3.11.16 and 3.12.3
- **Minimal Celery Version**: Unknown release; regression introduced by #10769, reproduced on main (`5.7.0b1`)
- **Minimal Kombu Version**: Unknown; environment uses `5.7.0a1`
- **Minimal Broker Version**: N/A; no running broker is needed
- **Minimal Result Backend Version**: N/A; no running result backend is needed
- **Minimal OS and/or Kernel Version**: Unknown; reproduced on Linux/WSL2, kernel `6.18.40.1-microsoft-standard-WSL2`
- **Minimal Broker Client Version**: N/A; no broker operations are involved
- **Minimal Result Backend Client Version**: N/A; no backend operations are involved

### Python Packages
<!-- Please fill the contents of pip freeze below -->
<details>
<summary><b><code>pip freeze</code> Output:</b></summary>
<p>

```text
alabaster==1.0.0
amqp==5.4.0
annotated-types==0.8.0
ast_serialize==0.11.2
attrs==26.1.0
azure-core==1.41.0
azure-identity==1.25.3
azure-storage-blob==12.30.1
babel==2.18.0
bandit==1.9.4
billiard==4.3.0
boto3==1.43.104
botocore==1.43.104
bump2version==1.0.1
bumpversion==0.6.0
cachetools==7.2.0
celery==5.6.3
certifi==2026.7.22
cffi==2.1.1
cfgv==3.5.0
charset-normalizer==3.5.1
click==8.5.0
click-didyoumean==0.3.1
click-plugins==1.1.1.2
click-repl==0.4.0
colorama==0.4.6
coverage==7.16.2
cryptography==50.0.1
debugpy==1.8.22
distlib==0.4.3
dnspython==2.8.0
docker==7.2.0
docutils==0.22.4
filelock==4.0.6
flake8==7.3.0
flake8-docstrings==1.7.0
gevent==26.8.0
google-api-core==2.39.0
google-auth==2.59.0
google-cloud-core==2.7.0
google-cloud-firestore==2.30.0
google-cloud-storage==3.15.0
google-crc32c==1.9.0
google-resumable-media==2.10.2
googleapis-common-protos==1.75.4
greenlet==3.5.6
grpcio==1.84.0
grpcio-status==1.84.0
identify==2.6.20
idna==3.20
imagesize==2.0.1
iniconfig==2.3.0
isodate==0.7.2
Jinja2==3.1.6
jmespath==1.1.0
kombu==5.7.0a1
librt==0.16.0
markdown-it-py==4.2.0
MarkupSafe==3.0.3
mccabe==0.7.0
mdurl==0.1.2
mock==5.2.0
moto==5.2.3
msal==1.39.0
msal-extensions==1.3.1
msgpack==1.2.2
mypy==2.3.1
mypy_extensions==1.1.0
nodeenv==1.11.0
opentelemetry-api==1.45.0
packaging==26.3
pathspec==1.1.1
platformdirs==4.12.1
pluggy==1.6.0
pre_commit==4.6.2
prompt_toolkit==3.0.53
proto-plus==1.28.4
protobuf==7.36.2
psutil==7.2.2
pyasn1==0.6.4
pyasn1_modules==0.4.2
pycodestyle==2.14.0
pycparser==3.0
pycurl==7.48.0
pydantic==2.13.5
pydantic_core==2.46.5
pydocstyle==6.3.0
pyflakes==3.4.0
Pygments==2.21.0
PyJWT==2.15.1
pymongo==4.18.0
pyperclip==1.11.0
pyproject-api==1.11.2
pytest==9.1.1
pytest-celery==1.3.0
pytest-click==1.1.0
pytest-cov==7.1.0
pytest-order==1.5.0
pytest-rerunfailures==16.6.1
pytest-subtests==0.15.0
pytest-timeout==2.4.0
pytest_docker_tools==3.1.10
python-dateutil==2.9.0.post0
python-discovery==1.6.1
python-memcached==1.62
PyYAML==6.0.3
redis==8.1.0
requests==2.34.2
responses==0.26.3
rich==15.0.0
roman-numerals==4.1.0
s3transfer==0.19.2
setuptools==84.0.0
six==1.17.0
snowballstemmer==3.1.1
Sphinx==9.1.0
sphinx-celery==2.1.3
sphinx-click==6.2.0
sphinx-testing==1.0.1
sphinx2rst==1.1.0
sphinxcontrib-applehelp==2.0.0
sphinxcontrib-devhelp==2.0.0
sphinxcontrib-htmlhelp==2.1.0
sphinxcontrib-jsmath==1.0.1
sphinxcontrib-qthelp==2.0.0
sphinxcontrib-serializinghtml==2.0.0
SQLAlchemy==2.0.54
stevedore==5.9.1
tenacity==9.1.4
tomli_w==1.2.0
tox==4.64.3
typing-inspection==0.4.4
typing_extensions==4.16.0
tzdata==2026.4
tzlocal==5.4.4
urllib3==1.26.20
vine==5.1.0
virtualenv==21.13.0
wcwidth==0.9.1
Werkzeug==3.1.9
wheel==0.48.0
xmltodict==1.0.4
zope.event==6.2
zope.interface==8.6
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

- IANA timezone data must contain `America/New_York`. The environment uses
  system zoneinfo data and has `tzdata==2026.4` installed.
- `tzlocal==5.4.4`, `billiard==4.3.0`, `vine==5.1.0`,
  `python-dateutil==2.9.0.post0`, and other installed versions are listed above.
- The configured in-memory broker/backend are only used to construct the app
  and produce diagnostics. No external services or daemon logs are needed.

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

Alternatively, the pytest-celery plugin can be used to create standalone reproduction scripts
that can be added to this report. See the pytest-celery documentation for more information at
pytest-celery.readthedocs.io
-->

<details>
<p>

```python
from datetime import datetime, timedelta
from zoneinfo import ZoneInfo

from celery import Celery
from celery.schedules import schedule

app = Celery('dst_repro', broker='memory://', backend='cache+memory://')
app.conf.timezone = 'America/New_York'
last_run_at = datetime(2026, 11, 1, 0, 30, tzinfo=ZoneInfo('America/New_York'))
s = schedule(
    timedelta(days=1), relative=True, nowfun=lambda: last_run_at, app=app,
)

print('remaining:', s.remaining_estimate(last_run_at))
print('is_due:', s.is_due(last_run_at))
assert s.remaining_estimate(last_run_at) == timedelta(seconds=88200)
assert s.is_due(last_run_at) == (False, 88200)
```

</p>
</details>

# Expected Behavior
<!-- Describe in detail what you expect to happen -->

For `relative=True` and `timedelta(days=1)`, advance by one local calendar
day and then round to midnight. A previous run at
`2026-11-01 00:30 EDT` should have its next deadline at
`2026-11-02 00:00 EST`.

At `now == last_run_at`, the expected result is:

```text
remaining: 1 day, 0:30:00
is_due: schedstate(is_due=False, next=88200.0)
```

The 88,200 seconds include the extra hour introduced by the DST rollback.

# Actual Behavior
<!--
Describe in detail what actually happened.
Please include a backtrace and surround it with triple backticks (```).
In addition, include the Celery daemon logs, the broker logs,
the result backend logs and system logs below if they will help us debug
the issue.
-->


On unchanged main, the test produces:

```text
remaining: -1 day, 23:30:00
is_due: schedstate(is_due=True, next=86400.0)
```

The included assertion fails:

```text
Traceback (most recent call last):
  File "repro.py", line 16, in <module>
    assert s.remaining_estimate(last_run_at) == timedelta(seconds=88200)
AssertionError
```

The calculation adds 86,400 elapsed seconds, reaching
`2026-11-01 23:30 EST`, then `delta_resolution()` rounds that down to
`2026-11-01 00:00 EDT`. This deadline is 1,800 seconds before `last_run_at`,
so `schedule.is_due()` considers the task immediately due. Beat can dispatch
additional runs on consecutive ticks before the deadline advances.

Related cases also fail: two-day relative intervals across DST, daily
relative intervals around spring-forward that round to the following date
instead of the intended date, and hourly relative schedules during Lord
Howe's half-hour rollback. Hourly schedules during a full repeated hour
must retain elapsed-time arithmetic so both occurrences can execute.

Suggested fix in PR #10818

## 2. Gold patch

```diff
diff --git a/celery/schedules.py b/celery/schedules.py
index c218eb9d956..3f8d59b63db 100644
--- a/celery/schedules.py
+++ b/celery/schedules.py
@@ -177,7 +177,19 @@ def is_due(self, last_run_at: datetime) -> tuple[bool, datetime]:
         rem_delta = self.remaining_estimate(last_run_at)
         remaining_s = max(rem_delta.total_seconds(), 0)
         if remaining_s == 0:
-            return schedstate(is_due=True, next=self.seconds)
+            next_s = self.seconds
+            if self.relative:
+                # The next rounded deadline can differ from the interval,
+                # especially across DST or after a late run / restart. Realign
+                # to the next rounded clock boundary and do not check past it.
+                now = self.maybe_make_aware(self.now())
+                now = now.astimezone(last_run_at.tzinfo)
+                next_s = self.remaining_estimate(now).total_seconds()
+                if next_s <= 0:
+                    # Preserve the interval for subsecond rounding and
+                    # zero or negative intervals with no future boundary.
+                    next_s = self.seconds
+            return schedstate(is_due=True, next=next_s)
         return schedstate(is_due=False, next=remaining_s)
 
     def __repr__(self) -> str:
diff --git a/celery/utils/time.py b/celery/utils/time.py
index 5ae2e1e0ec2..0e346e438c4 100644
--- a/celery/utils/time.py
+++ b/celery/utils/time.py
@@ -217,6 +217,22 @@ def delta_resolution(dt: datetime, delta: timedelta) -> datetime:
     return dt
 
 
+def _relative_end_dates(dt: datetime, delta: timedelta) -> list[datetime]:
+    """Return UTC occurrences of a rounded local deadline."""
+    rounded = delta_resolution(dt, delta).replace(microsecond=0)
+    dates = []
+    for fold in (0, 1):
+        candidate = rounded.replace(fold=fold)
+        if _is_imaginary(candidate, candidate.tzinfo):
+            resolved = dateutil_tz.resolve_imaginary(candidate)
+            # Some timezone implementations misidentify rollback times as
+            # gaps. A genuine gap must resolve forwards, never backwards.
+            if resolved > candidate:
+                candidate = resolved
+        dates.append(candidate.astimezone(timezone.utc))
+    return dates
+
+
 def remaining(
         start: datetime, ends_in: timedelta | ffwd, now: datetime | None = None,
         relative: bool = False) -> timedelta:
@@ -224,6 +240,10 @@ def remaining(
 
     For example, "how many seconds left for 30 seconds after start?"
 
+    For relative schedules, the deadline is the last rounded local boundary at
+    or before ``start + ends_in`` in real time, never at or before ``start``;
+    day intervals use calendar days.
+
     Arguments:
         start (~datetime.datetime): Starting date.
         ends_in (~datetime.timedelta, ~celery.utils.time.ffwd): The end delta.
@@ -237,12 +257,40 @@ def remaining(
         ~datetime.timedelta: Remaining time.
     """
     now = now or datetime.now(datetime_timezone.utc)
-    if isinstance(ends_in, timedelta):
+    if isinstance(ends_in, timedelta) and not (
+            relative and ends_in >= timedelta(days=1)):
         end_date = add_seconds_to_datetime(start, ends_in.total_seconds())
     else:
+        # Day-resolution relative schedules advance by local calendar days.
+        # An elapsed-time addition can land on the wrong date across DST.
         end_date = start + ends_in
     if relative:
-        end_date = delta_resolution(end_date, ends_in).replace(microsecond=0)
+        candidates = _relative_end_dates(end_date, ends_in)
+        start_utc = start.astimezone(timezone.utc)
+        if ends_in >= timedelta(days=1):
+            # Use the first midnight after start, including a repeated
+            # midnight whose first occurrence has already passed.
+            future = [dt for dt in candidates if dt > start_utc]
+            end_date = min(future, default=end_date.astimezone(timezone.utc))
+        else:
+            end_utc = start_utc + ends_in
+            # Rounding may enter an ambiguous period even when the
+            # unrounded time is outside it. Choose by the UTC occurrence.
+            before_end = [dt for dt in candidates if dt <= end_utc]
+            rounded = max(before_end) if before_end else min(candidates)
+            if ends_in >= timedelta(minutes=1) and rounded <= start_utc:
+                # A partial-hour rollback can put the rounded boundary
+                # before start. Consider both the next clock boundary and
+                # the calendar boundary, including both occurrences.
+                unit = (timedelta(hours=1) if ends_in >= timedelta(hours=1)
+                        else timedelta(minutes=1))
+                candidates += _relative_end_dates(end_date + unit, ends_in)
+                candidates += _relative_end_dates(start + ends_in, ends_in)
+                future = [dt for dt in candidates if dt > start_utc]
+                before_end = [dt for dt in future if dt <= end_utc]
+                rounded = (max(before_end) if before_end
+                           else min(future, default=end_utc))
+            end_date = rounded
 
     # Using UTC to calculate real time difference.
     # Python by default uses wall time in arithmetic between datetimes with
diff --git a/docs/userguide/periodic-tasks.rst b/docs/userguide/periodic-tasks.rst
index 2a943b12c44..0fa389d1b51 100644
--- a/docs/userguide/periodic-tasks.rst
+++ b/docs/userguide/periodic-tasks.rst
@@ -257,6 +257,18 @@ Available Fields
     second, minute, hour or day depending on the period of the
     :class:`~datetime.timedelta`.
 
+    Intervals of a day or more advance by local calendar days before
+    rounding to midnight. For example, ``timedelta(days=1)`` becomes due
+    at the next midnight even when a DST change makes the day 23 or 25
+    hours long. If midnight falls in a DST gap, the deadline moves forward
+    by the change in UTC offset to an existing local time.
+    If midnight occurs twice, the first occurrence after the previous run
+    is used.
+
+    When an entry runs late, such as after a :program:`celery beat` restart,
+    the next check aligns to the next rounded clock boundary rather than
+    drifting from the actual execution time.
+
     By default `relative` is false, the frequency isn't rounded and will be
     relative to the time when :program:`celery beat` was started.
```

## 3. Test patch

```diff
diff --git a/t/integration/test_beat.py b/t/integration/test_beat.py
index 499813e69ff..ead4692365f 100644
--- a/t/integration/test_beat.py
+++ b/t/integration/test_beat.py
@@ -1,9 +1,11 @@
-from datetime import datetime, timedelta
+from datetime import datetime, timedelta, timezone
 from threading import Event, Thread
 from time import monotonic, sleep
 from uuid import uuid4
+from zoneinfo import ZoneInfo
 
 import pytest
+from dateutil import tz as dateutil_tz
 
 from celery import beat
 from celery.schedules import crontab
@@ -12,6 +14,155 @@
 from .conftest import flaky
 
 
+class test_beat_interval_timezones:
+    @flaky
+    @pytest.mark.usefixtures('celery_session_worker')
+    @pytest.mark.parametrize('tz_factory', [
+        pytest.param(ZoneInfo, id='zoneinfo'),
+        pytest.param(dateutil_tz.gettz, id='dateutil'),
+    ])
+    @pytest.mark.parametrize(
+        'timezone_name,interval,relative,last_run,due_at,next_due_at', [
+            pytest.param(
+                'America/New_York', timedelta(days=1), True,
+                datetime(2026, 11, 1, 0, 30), datetime(2026, 11, 2),
+                datetime(2026, 11, 3),
+                id='daily-fall-back',
+            ),
+            pytest.param(
+                'America/New_York', timedelta(days=1), True,
+                datetime(2026, 3, 7, 23, 30), datetime(2026, 3, 8),
+                datetime(2026, 3, 9),
+                id='daily-spring-forward',
+            ),
+            pytest.param(
+                'America/New_York', timedelta(days=1), True,
+                datetime(2026, 3, 8, 0, 30), datetime(2026, 3, 9),
+                datetime(2026, 3, 10),
+                id='daily-across-spring-forward',
+            ),
+            pytest.param(
+                'America/New_York', timedelta(hours=1), True,
+                datetime(2026, 3, 8, 1, 30), datetime(2026, 3, 8, 3),
+                datetime(2026, 3, 8, 4),
+                id='hourly-across-spring-forward',
+            ),
+            pytest.param(
+                'Australia/Lord_Howe', timedelta(hours=1), True,
+                datetime(2026, 10, 4, 1, 15), datetime(2026, 10, 4, 2, 30),
+                datetime(2026, 10, 4, 3),
+                id='hourly-half-hour-spring-forward',
+            ),
+            pytest.param(
+                'Africa/Cairo', timedelta(days=1), True,
+                datetime(2026, 4, 23, 23, 30), datetime(2026, 4, 24, 1),
+                datetime(2026, 4, 25),
+                id='daily-cairo-midnight-gap',
+            ),
+            pytest.param(
+                'America/Havana', timedelta(days=1), True,
+                datetime(2026, 3, 7, 23, 30), datetime(2026, 3, 8, 1),
+                datetime(2026, 3, 9),
+                id='daily-havana-midnight-gap',
+            ),
+            pytest.param(
+                'America/Goose_Bay', timedelta(days=1), True,
+                datetime(2000, 10, 28, 23, 30, fold=1),
+                datetime(2000, 10, 29, fold=1),
+                datetime(2000, 10, 30),
+                id='daily-repeated-midnight',
+            ),
+            pytest.param(
+                'Pacific/Chatham', timedelta(hours=2), True,
+                datetime(2026, 4, 5, 2, 45),
+                datetime(2026, 4, 5, 3, fold=1),
+                datetime(2026, 4, 5, 5),
+                id='two-hours-after-repeated-period',
+            ),
+            pytest.param(
+                'Australia/Lord_Howe', timedelta(hours=1), True,
+                datetime(2026, 4, 5, 1), datetime(2026, 4, 5, 2),
+                datetime(2026, 4, 5, 3),
+                id='hourly-half-hour-fall-back',
+            ),
+            pytest.param(
+                'America/New_York', timedelta(days=1), False,
+                datetime(2026, 11, 1, 0, 30), datetime(2026, 11, 1, 23, 30),
+                datetime(2026, 11, 2, 23, 30),
+                id='elapsed-day-fall-back',
+            ),
+            pytest.param(
+                'America/New_York', timedelta(days=1), False,
+                datetime(2026, 3, 7, 23, 30), datetime(2026, 3, 9, 0, 30),
+                datetime(2026, 3, 10, 0, 30),
+                id='elapsed-day-spring-forward',
+            ),
+            pytest.param(
+                'Africa/Cairo', timedelta(days=1), False,
+                datetime(2026, 4, 23, 23, 30), datetime(2026, 4, 25, 0, 30),
+                datetime(2026, 4, 26, 0, 30),
+                id='elapsed-day-midnight-gap',
+            ),
+        ],
+    )
+    def test_dispatches_once_at_deadline(
+        self, app, monkeypatch, timezone_name, interval, relative,
+        last_run, due_at, next_due_at, tz_factory,
+    ):
+        zone = tz_factory(timezone_name)
+        app.conf.timezone = zone
+        last_run = last_run.replace(tzinfo=zone)
+        due_utc = due_at.replace(tzinfo=zone).astimezone(timezone.utc)
+        now = last_run
+        # Control only Beat's clock; the broker and worker use real time.
+        monkeypatch.setattr(app, 'now', lambda: now)
+        task_id = uuid4().hex
+        scheduler = beat.Scheduler(app=app, lazy=True)
+        entry = scheduler.add(
+            name='timezone-interval', task=add.name, args=(1, 2),
+            schedule=interval, relative=relative, last_run_at=last_run,
+            options={'task_id': task_id},
+        )
+
+        assert scheduler.tick() > 0
+        assert scheduler.schedule[entry.name].total_run_count == 0
+
+        # Move through the transition without waiting for wall-clock time.
+        now = (due_utc - timedelta(seconds=1)).astimezone(zone)
+        assert scheduler.tick() > 0
+        assert scheduler.schedule[entry.name].total_run_count == 0
+
+        now = due_utc.astimezone(zone)
+        assert scheduler.tick() == 0
+        assert app.AsyncResult(task_id).get(timeout=30) == 3
+        assert scheduler.schedule[entry.name].total_run_count == 1
+        last_dispatch = scheduler.schedule[entry.name].last_run_at
+        assert last_dispatch.astimezone(timezone.utc) == due_utc
+
+        # Further ticks must not dispatch the same deadline again.
+        assert scheduler.tick() > 0
+        now = (due_utc + timedelta(seconds=1)).astimezone(zone)
+        assert scheduler.tick() > 0
+        assert scheduler.schedule[entry.name].total_run_count == 1
+
+        # Keep the populated heap and verify the following run as well.
+        next_due_utc = next_due_at.replace(tzinfo=zone).astimezone(timezone.utc)
+        next_task_id = uuid4().hex
+        scheduler.schedule[entry.name].options['task_id'] = next_task_id
+        now = (next_due_utc - timedelta(seconds=1)).astimezone(zone)
+        assert scheduler.tick() > 0
+        assert scheduler.schedule[entry.name].total_run_count == 1
+
+        now = next_due_utc.astimezone(zone)
+        assert scheduler.tick() == 0
+        assert app.AsyncResult(next_task_id).get(timeout=30) == 3
+        assert scheduler.schedule[entry.name].total_run_count == 2
+        last_dispatch = scheduler.schedule[entry.name].last_run_at
+        assert last_dispatch.astimezone(timezone.utc) == next_due_utc
+        assert scheduler.tick() > 0
+        assert scheduler.schedule[entry.name].total_run_count == 2
+
+
 class test_beat_cron_starting_deadline:
     @flaky
     @pytest.mark.usefixtures('celery_session_worker')
diff --git a/t/unit/app/test_beat.py b/t/unit/app/test_beat.py
index 99a8a75a1fe..339426db3ba 100644
--- a/t/unit/app/test_beat.py
+++ b/t/unit/app/test_beat.py
@@ -446,6 +446,35 @@ def test_ticks_microseconds(self):
         expected_time = now_ts + 0.5 - 0.010
         assert scheduler._heap[0].time == expected_time
 
+    def test_tick_daily_relative_spring_forward(self, monkeypatch):
+        self.app.conf.timezone = 'America/New_York'
+        tz = ZoneInfo('America/New_York')
+        now = datetime(2026, 3, 8, tzinfo=tz)
+        monkeypatch.setattr(self.app, 'now', lambda: now)
+        scheduler = mScheduler(app=self.app, lazy=True)
+        entry = scheduler.add(
+            name='daily', task='t.fake.task',
+            schedule=timedelta(days=1), relative=True,
+            last_run_at=datetime(2026, 3, 7, tzinfo=tz),
+        )
+
+        assert scheduler.tick() == 0
+        assert scheduler.schedule[entry.name].total_run_count == 1
+
+        # The next midnight is 23 elapsed hours away, including heap drift.
+        next_delay = scheduler._heap[0].time - now.timestamp()
+        assert next_delay == pytest.approx(82800, abs=0.02, rel=0)
+
+        now = datetime(2026, 3, 8, 23, 59, 59, tzinfo=tz)
+        assert scheduler.tick() > 0
+        assert scheduler.schedule[entry.name].total_run_count == 1
+
+        now = datetime(2026, 3, 9, tzinfo=tz)
+        assert scheduler.tick() == 0
+        assert scheduler.schedule[entry.name].total_run_count == 2
+        assert scheduler.tick() > 0
+        assert scheduler.schedule[entry.name].total_run_count == 2
+
     def test_ticks_schedule_change(self):
         # initialise schedule and check heap is not initialized
         scheduler = mScheduler(app=self.app)
diff --git a/t/unit/app/test_schedules.py b/t/unit/app/test_schedules.py
index dae466be2e6..0bd952fea67 100644
--- a/t/unit/app/test_schedules.py
+++ b/t/unit/app/test_schedules.py
@@ -7,6 +7,7 @@
 from unittest.mock import Mock
 
 import pytest
+from dateutil import tz as dateutil_tz
 
 from celery.exceptions import ImproperlyConfigured
 from celery.schedules import ParseException, crontab, crontab_parser, schedule, solar
@@ -252,6 +253,233 @@ def test_is_not_due_before_fall_back_relative(self):
         s = schedule(timedelta(hours=1), relative=True, nowfun=lambda: now, app=self.app)
         assert s.is_due(last_run_at) == (False, 2)
 
+    @pytest.mark.parametrize('relative', [False, True])
+    @pytest.mark.parametrize('interval,relative_next', [
+        pytest.param(timedelta(seconds=0.1), 0.1, id='subsecond'),
+        pytest.param(timedelta(seconds=1), 0.25, id='second'),
+        pytest.param(timedelta(0), 0, id='zero'),
+        pytest.param(timedelta(seconds=-1), 0, id='negative'),
+    ])
+    def test_next_check_for_short_intervals(
+        self, interval, relative_next, relative,
+    ):
+        now = datetime(2026, 1, 1, microsecond=750000, tzinfo=timezone.utc)
+        s = schedule(
+            interval, relative=relative, nowfun=lambda: now, app=self.app,
+        )
+        next_check = (relative_next if relative
+                      else max(interval.total_seconds(), 0))
+        assert s.is_due(now - timedelta(seconds=10)) == (True, next_check)
+
+    @pytest.mark.parametrize('relative,expected_next', [
+        (True, 30),
+        (False, 3600),
+    ])
+    def test_next_check_realigns_after_late_run(self, relative, expected_next):
+        # When an hourly task runs late at 10:59:30, relative=True realigns
+        # to the next hour boundary (11:00:00) in 30 seconds.
+        last_run_at = datetime(2026, 1, 1, 9, 0, 0, tzinfo=timezone.utc)
+        now = datetime(2026, 1, 1, 10, 59, 30, tzinfo=timezone.utc)
+        s = schedule(
+            timedelta(hours=1), relative=relative, nowfun=lambda: now,
+            app=self.app,
+        )
+        assert s.is_due(last_run_at) == (True, expected_next)
+
+    @pytest.mark.parametrize('tz_factory', [
+        pytest.param(ZoneInfo, id='zoneinfo'),
+        pytest.param(dateutil_tz.gettz, id='dateutil'),
+    ])
+    @pytest.mark.parametrize('zone,interval,last_run_at,due_at,next_check', [
+        pytest.param(
+            'America/New_York', timedelta(days=1),
+            datetime(2026, 11, 1, 0, 30), datetime(2026, 11, 2),
+            86400,
+            id='daily-fall-back',
+        ),
+        pytest.param(
+            'America/New_York', timedelta(days=2),
+            datetime(2026, 10, 31, 0, 30), datetime(2026, 11, 2),
+            172800,
+            id='two-days-fall-back',
+        ),
+        pytest.param(
+            'America/New_York', timedelta(days=1),
+            datetime(2026, 3, 7, 23, 30), datetime(2026, 3, 8),
+            82800,
+            id='daily-spring-forward',
+        ),
+        pytest.param(
+            'America/New_York', timedelta(days=1),
+            datetime(2026, 3, 8, 0, 30), datetime(2026, 3, 9),
+            86400,
+            id='daily-across-spring-forward',
+        ),
+        pytest.param(
+            'America/New_York', timedelta(hours=1),
+            datetime(2026, 3, 8, 1, 30), datetime(2026, 3, 8, 3),
+            3600,
+            id='hourly-across-spring-forward',
+        ),
+        pytest.param(
+            'Australia/Lord_Howe', timedelta(hours=1),
+            datetime(2026, 10, 4, 1, 15), datetime(2026, 10, 4, 2, 30),
+            1800,
+            id='hourly-half-hour-spring-forward',
+        ),
+        pytest.param(
+            'America/New_York', timedelta(days=2),
+            datetime(2026, 3, 6, 23, 30), datetime(2026, 3, 8),
+            169200,
+            id='two-days-spring-forward',
+        ),
+        pytest.param(
+            'Australia/Lord_Howe', timedelta(hours=1),
+            datetime(2026, 4, 5, 1), datetime(2026, 4, 5, 2),
+            3600,
+            id='hourly-half-hour-fall-back',
+        ),
+        pytest.param(
+            'America/New_York', timedelta(hours=1),
+            datetime(2026, 11, 1, 1, 15),
+            datetime(2026, 11, 1, 1, fold=1),
+            3600,
+            id='hourly-repeated-hour',
+        ),
+        pytest.param(
+            'America/Havana', timedelta(days=1),
+            datetime(2026, 3, 7, 23, 30), datetime(2026, 3, 8, 1),
+            82800,
+            id='daily-midnight-spring-forward',
+        ),
+        pytest.param(
+            'America/Havana', timedelta(days=2),
+            datetime(2026, 3, 6, 23, 30), datetime(2026, 3, 8, 1),
+            169200,
+            id='two-days-midnight-spring-forward',
+        ),
+        pytest.param(
+            'America/Havana', timedelta(days=1),
+            datetime(2026, 10, 31, 23, 30), datetime(2026, 11, 1),
+            90000,
+            id='daily-midnight-fall-back',
+        ),
+        pytest.param(
+            'Asia/Singapore', timedelta(hours=1),
+            datetime(1945, 9, 11, 23),
+            datetime(1945, 9, 11, 23, fold=1),
+            3600,
+            id='hourly-ninety-minute-fall-back',
+        ),
+        pytest.param(
+            'Pacific/Nauru', timedelta(hours=1),
+            datetime(1942, 8, 28, 23),
+            datetime(1942, 8, 28, 22, fold=1),
+            3600,
+            id='hourly-two-and-half-hours-fall-back',
+        ),
+        pytest.param(
+            'Asia/Kathmandu', timedelta(days=1),
+            datetime(1985, 12, 31, 23, 50), datetime(1986, 1, 1, 0, 15),
+            85500,
+            id='daily-quarter-hour-midnight-gap',
+        ),
+        pytest.param(
+            'Pacific/Apia', timedelta(days=1),
+            datetime(2011, 12, 29, 23, 30), datetime(2011, 12, 31),
+            86400,
+            id='daily-skipped-date',
+        ),
+        pytest.param(
+            'Pacific/Kwajalein', timedelta(days=1),
+            datetime(1969, 9, 30, 0, 30), datetime(1969, 10, 1),
+            86400,
+            id='daily-twenty-three-hour-fall-back',
+        ),
+        pytest.param(
+            'America/Goose_Bay', timedelta(days=1),
+            datetime(2000, 10, 28, 23, 30, fold=1),
+            datetime(2000, 10, 29, fold=1),
+            86400,
+            id='daily-second-midnight',
+        ),
+        pytest.param(
+            'America/Goose_Bay', timedelta(hours=1),
+            datetime(2000, 10, 28, 23, 1), datetime(2000, 10, 29),
+            3600,
+            id='hourly-first-midnight',
+        ),
+        pytest.param(
+            'America/Goose_Bay', timedelta(hours=1),
+            datetime(2000, 10, 28, 23, 1, fold=1),
+            datetime(2000, 10, 29, fold=1),
+            3600,
+            id='hourly-second-midnight',
+        ),
+        pytest.param(
+            'Pacific/Chatham', timedelta(hours=2),
+            datetime(2026, 4, 5, 2, 45),
+            datetime(2026, 4, 5, 3, fold=1),
+            7200,
+            id='two-hours-after-repeated-period',
+        ),
+        pytest.param(
... (59 more lines, see the PR)
```

## 4. FAIL_TO_PASS tests (first 40)

- `t/unit/app/test_beat.py::test_Scheduler::test_tick_daily_relative_spring_forward`
- `t/unit/app/test_schedules.py::test_schedule::test_next_check_for_short_intervals[second-True]`
- `t/unit/app/test_schedules.py::test_schedule::test_next_check_realigns_after_late_run[True-30]`
- `t/unit/app/test_schedules.py::test_schedule::test_relative_schedule_across_dst[daily-across-spring-forward-dateutil]`
- `t/unit/app/test_schedules.py::test_schedule::test_relative_schedule_across_dst[daily-across-spring-forward-zoneinfo]`
- `t/unit/app/test_schedules.py::test_schedule::test_relative_schedule_across_dst[daily-cairo-midnight-gap-dateutil]`
- `t/unit/app/test_schedules.py::test_schedule::test_relative_schedule_across_dst[daily-cairo-midnight-gap-zoneinfo]`
- `t/unit/app/test_schedules.py::test_schedule::test_relative_schedule_across_dst[daily-fall-back-dateutil]`
- `t/unit/app/test_schedules.py::test_schedule::test_relative_schedule_across_dst[daily-fall-back-zoneinfo]`
- `t/unit/app/test_schedules.py::test_schedule::test_relative_schedule_across_dst[daily-midnight-spring-forward-dateutil]`
- `t/unit/app/test_schedules.py::test_schedule::test_relative_schedule_across_dst[daily-midnight-spring-forward-zoneinfo]`
- `t/unit/app/test_schedules.py::test_schedule::test_relative_schedule_across_dst[daily-quarter-hour-midnight-gap-dateutil]`
- `t/unit/app/test_schedules.py::test_schedule::test_relative_schedule_across_dst[daily-quarter-hour-midnight-gap-zoneinfo]`
- `t/unit/app/test_schedules.py::test_schedule::test_relative_schedule_across_dst[daily-second-midnight-dateutil]`
- `t/unit/app/test_schedules.py::test_schedule::test_relative_schedule_across_dst[daily-second-midnight-zoneinfo]`
- `t/unit/app/test_schedules.py::test_schedule::test_relative_schedule_across_dst[daily-skipped-date-dateutil]`
- `t/unit/app/test_schedules.py::test_schedule::test_relative_schedule_across_dst[daily-skipped-date-zoneinfo]`
- `t/unit/app/test_schedules.py::test_schedule::test_relative_schedule_across_dst[daily-spring-forward-dateutil]`
- `t/unit/app/test_schedules.py::test_schedule::test_relative_schedule_across_dst[daily-spring-forward-zoneinfo]`
- `t/unit/app/test_schedules.py::test_schedule::test_relative_schedule_across_dst[daily-three-hours-fall-back-dateutil]`
- `t/unit/app/test_schedules.py::test_schedule::test_relative_schedule_across_dst[daily-three-hours-fall-back-zoneinfo]`
- `t/unit/app/test_schedules.py::test_schedule::test_relative_schedule_across_dst[daily-twenty-three-hour-fall-back-dateutil]`
- `t/unit/app/test_schedules.py::test_schedule::test_relative_schedule_across_dst[daily-twenty-three-hour-fall-back-zoneinfo]`
- `t/unit/app/test_schedules.py::test_schedule::test_relative_schedule_across_dst[hourly-across-spring-forward-dateutil]`
- `t/unit/app/test_schedules.py::test_schedule::test_relative_schedule_across_dst[hourly-across-spring-forward-zoneinfo]`
- `t/unit/app/test_schedules.py::test_schedule::test_relative_schedule_across_dst[hourly-first-midnight-dateutil]`
- `t/unit/app/test_schedules.py::test_schedule::test_relative_schedule_across_dst[hourly-first-midnight-zoneinfo]`
- `t/unit/app/test_schedules.py::test_schedule::test_relative_schedule_across_dst[hourly-half-hour-fall-back-dateutil]`
- `t/unit/app/test_schedules.py::test_schedule::test_relative_schedule_across_dst[hourly-half-hour-fall-back-zoneinfo]`
- `t/unit/app/test_schedules.py::test_schedule::test_relative_schedule_across_dst[hourly-half-hour-spring-forward-dateutil]`
- `t/unit/app/test_schedules.py::test_schedule::test_relative_schedule_across_dst[hourly-half-hour-spring-forward-zoneinfo]`
- `t/unit/app/test_schedules.py::test_schedule::test_relative_schedule_across_dst[hourly-ninety-minute-fall-back-dateutil]`
- `t/unit/app/test_schedules.py::test_schedule::test_relative_schedule_across_dst[hourly-ninety-minute-fall-back-zoneinfo]`
- `t/unit/app/test_schedules.py::test_schedule::test_relative_schedule_across_dst[hourly-repeated-hour-dateutil]`
- `t/unit/app/test_schedules.py::test_schedule::test_relative_schedule_across_dst[hourly-repeated-hour-zoneinfo]`
- `t/unit/app/test_schedules.py::test_schedule::test_relative_schedule_across_dst[hourly-second-midnight-dateutil]`
- `t/unit/app/test_schedules.py::test_schedule::test_relative_schedule_across_dst[hourly-second-midnight-zoneinfo]`
- `t/unit/app/test_schedules.py::test_schedule::test_relative_schedule_across_dst[hourly-two-and-half-hours-fall-back-dateutil]`
- `t/unit/app/test_schedules.py::test_schedule::test_relative_schedule_across_dst[hourly-two-and-half-hours-fall-back-zoneinfo]`
- `t/unit/app/test_schedules.py::test_schedule::test_relative_schedule_across_dst[two-days-fall-back-dateutil]`
