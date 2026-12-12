# celery__celery-10769

- repo: `celery/celery`, created: 2026-10-02, base_commit: `5465f66c9101`
- PR: https://github.com/celery/celery/pull/10769
- issue: https://github.com/celery/celery/issues/6438
- FAIL_TO_PASS: 90 tests, PASS_TO_PASS: 260 tests, collection_error: **yes**

## 1. Issue (what the agent sees)

Celery beat stops sending tasks on DST changes
On the DST end that happened this weekend for Europe (the 2020-10-29, for CET/CEST or Europe/Paris), celery beat stopped sending tasks that should be running every minutes.

Note: AFAIK, Europe _may_ stop DST change by 2021. so this bug may become irrelevant for Europe/CET/CEST. But other country may still encounter it.
> On 26 March 2019, the European Parliament [...] [supports] a stop to the seasonal clock changes by 2021.
-- https://ec.europa.eu/transport/themes/summertime_en

<!--
Please fill this template entirely and do not erase parts of it.
We reserve the right to close without a response
bug reports which are incomplete.
-->


# Checklist
<!--
To check an item on the list replace [ ] with [x].
-->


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
This is not the first time DST change cause some issue. Example:

* https://github.com/celery/celery/pull/4403

#### Possible Duplicates
* None

## Environment & Settings
<!-- Include the contents of celery --version below -->
**Celery version**: 5.0.1 (singularity)
<!-- Include the output of celery -A proj report below -->
<details>
<summary><b><code>celery report</code> Output:</b></summary>
<p>

```
software -> celery:5.0.1 (singularity) kombu:5.0.2 py:3.8.5
            billiard:3.6.3.0 py-amqp:5.0.1
platform -> system:Linux arch:64bit, ELF
            kernel version:5.4.0-48-generic imp:CPython
loader   -> celery.loaders.app.AppLoader
settings -> transport:pyamqp results:disabled

broker_url: 'amqp://guest:********@localhost:5672//'
deprecated_settings: None
timezone: 'Europe/Paris'
enable_utc: True
beat_schedule: {
    'add-every-10-seconds': {   'args': (16, 16),
                                'schedule': 10.0,
                                'task': 'tasks.add'}}
```

</p>
</details>

# Steps to Reproduce
The repository https://github.com/PierreF/celery-dst-issue contains code & README to reproduce steps.

But the idea is:


* Have any tasks running every minutes (I think anything more often than every hour).
* Start celery beat few minutes before DST end (at least for CET/CEST, probably because the "same" time happen twice. It is 2:00 CEST then one hour later it's 2:00 CET).
* See that minutely tasks stop running after DST change.

## Required Dependencies
I believe version does not matter. I've tested with

<!-- Please fill the required dependencies to reproduce this issue -->


* **Minimal Python Version**: 3.8.5
* **Minimal Celery Version**: master as of 2020-10-26, shown as 5.0.1
* **Minimal Kombu Version**: 5.0.2
* **Minimal Broker Version**: RabbitMQ 3.8.5
* **Minimal Result Backend Version**: none
* **Minimal OS and/or Kernel Version**: Ubuntu 20.04 with Linux 5.4.0-48-generic
* **Minimal Broker Client Version**: amqp==5.0.1
* **Minimal Result Backend Client Version**: none

### Python Packages
<!-- Please fill the contents of pip freeze below -->
<details>
<summary><b><code>pip freeze</code> Output:</b></summary>
<p>

```
amqp==5.0.1
appdirs==1.4.3
billiard==3.6.3.0
CacheControl==0.12.6
celery==5.0.1
certifi==2019.11.28
chardet==3.0.4
click==7.1.2
click-didyoumean==0.0.3
click-repl==0.1.6
colorama==0.4.3
contextlib2==0.6.0
distlib==0.3.0
distro==1.4.0
html5lib==1.0.1
idna==2.8
ipaddr==2.2.0
kombu==5.0.2
lockfile==0.12.2
msgpack==0.6.2
packaging==20.3
pep517==0.8.2
progress==1.5
prompt-toolkit==3.0.8
pyparsing==2.4.6
pytoml==0.1.21
pytz==2020.1
requests==2.22.0
retrying==1.3.3
six==1.14.0
urllib3==1.25.8
vine==5.0.0
wcwidth==0.2.5
webencodings==0.5.1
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

See https://github.com/PierreF/celery-dst-issue

<details>
<p>

```bash
sudo apt-get install faketime
git clone https://github.com/PierreF/celery-dst-issue
cd celery-dst-issue
mkvirtualenv -p /usr/bin/python3 celery
pip install celery
docker run -d --name celery-rabbitmq -p 127.0.0.1:5672:5672 rabbitmq:3
rm celerybeat-schedule
faketime '2020-10-25 00:58:30Z' celery -A tasks worker --loglevel=INFO -B
```

</p>
</details>

# Expected Behavior
<!-- Describe in detail what you expect to happen -->

The tasks add-every-10-seconds runs every 10 seconds

# Actual Behavior
<!--
Describe in detail what actually happened.
Please include a backtrace and surround it with triple backticks (```).
In addition, include the Celery daemon logs, the broker logs,
the result backend logs and system logs below if they will help us debug
the issue.
-->

The tasks add-every-10-seconds runs every 10 seconds before the DST change but stop after DST change.

## 2. Gold patch

```diff
diff --git a/Changelog.rst b/Changelog.rst
index f050affc951..388d9757570 100644
--- a/Changelog.rst
+++ b/Changelog.rst
@@ -12,6 +12,10 @@ an overview of what's new in Celery 5.6.
 Unreleased
 ==========
 
+- ``countdown`` and numeric ``expires`` now use elapsed seconds across DST
+  transitions instead of wall-clock arithmetic in task protocols 1 and 2.
+  Timedelta-based Beat schedules also continue running across DST fall-back
+  transitions (#10769, #6438).
 - Fix ``%%`` in node and host format strings to produce a literal percent sign.
   Previously ``%%h``, ``%%n`` and ``%%d`` expanded the variable after an extra
   percent sign. Log and pid file paths passed through ``celery multi`` are formatted
diff --git a/celery/app/amqp.py b/celery/app/amqp.py
index 2b593291db1..22f5fc4cb02 100644
--- a/celery/app/amqp.py
+++ b/celery/app/amqp.py
@@ -2,7 +2,6 @@
 import numbers
 from collections import namedtuple
 from collections.abc import Mapping
-from datetime import timedelta
 from weakref import WeakValueDictionary
 
 from kombu import Connection, Consumer, Exchange, Producer, Queue, pools
@@ -14,7 +13,7 @@
 from celery.utils.nodenames import anon_nodename
 from celery.utils.saferepr import saferepr
 from celery.utils.text import indent as textindent
-from celery.utils.time import maybe_make_aware
+from celery.utils.time import add_seconds_to_datetime, maybe_make_aware
 
 from . import routes as _routes
 
@@ -345,14 +344,14 @@ def as_task_v2(self, task_id, name, args=None, kwargs=None,
             now = now or self.app.now()
             timezone = timezone or self.app.timezone
             eta = maybe_make_aware(
-                now + timedelta(seconds=countdown), tz=timezone,
+                add_seconds_to_datetime(now, countdown), tz=timezone,
             )
         if isinstance(expires, numbers.Real):
             self._verify_seconds(expires, 'expires')
             now = now or self.app.now()
             timezone = timezone or self.app.timezone
             expires = maybe_make_aware(
-                now + timedelta(seconds=expires), tz=timezone,
+                add_seconds_to_datetime(now, expires), tz=timezone,
             )
         if not isinstance(eta, str):
             eta = eta and eta.isoformat()
@@ -436,11 +435,11 @@ def as_task_v1(self, task_id, name, args=None, kwargs=None,
         if countdown:  # convert countdown to ETA
             self._verify_seconds(countdown, 'countdown')
             now = now or self.app.now()
-            eta = now + timedelta(seconds=countdown)
+            eta = add_seconds_to_datetime(now, countdown)
         if isinstance(expires, numbers.Real):
             self._verify_seconds(expires, 'expires')
             now = now or self.app.now()
-            expires = now + timedelta(seconds=expires)
+            expires = add_seconds_to_datetime(now, expires)
         if not isinstance(eta, str):
             eta = eta and eta.isoformat()
         if not isinstance(expires, str):
diff --git a/celery/utils/time.py b/celery/utils/time.py
index ca30508966a..e54b29b5d6b 100644
--- a/celery/utils/time.py
+++ b/celery/utils/time.py
@@ -34,7 +34,7 @@
     'LocalTimezone', 'timezone', 'maybe_timedelta',
     'delta_resolution', 'remaining', 'rate', 'weekday',
     'humanize_seconds', 'maybe_iso8601', 'is_naive',
-    'make_aware', 'localize', 'to_utc', 'maybe_make_aware',
+    'add_seconds_to_datetime', 'make_aware', 'localize', 'to_utc', 'maybe_make_aware',
     'ffwd', 'utcoffset', 'adjust_timestamp',
     'get_exponential_backoff_interval',
 )
@@ -211,12 +211,13 @@ def delta_resolution(dt: datetime, delta: timedelta) -> datetime:
     args = dt.year, dt.month, dt.day, dt.hour, dt.minute, dt.second
     for res, predicate in resolutions:
         if predicate(delta) >= 1.0:
-            return datetime(*args[:res], tzinfo=dt.tzinfo)
+            # Keep the same occurrence when rounding a repeated local time.
+            return datetime(*args[:res], tzinfo=dt.tzinfo, fold=dt.fold)
     return dt
 
 
 def remaining(
-        start: datetime, ends_in: timedelta, now: datetime | None = None,
+        start: datetime, ends_in: timedelta | ffwd, now: datetime | None = None,
         relative: bool = False) -> timedelta:
     """Calculate the real remaining time for a start date and a timedelta.
 
@@ -224,7 +225,7 @@ def remaining(
 
     Arguments:
         start (~datetime.datetime): Starting date.
-        ends_in (~datetime.timedelta): The end delta.
+        ends_in (~datetime.timedelta, ~celery.utils.time.ffwd): The end delta.
         relative (bool): If enabled the end time will be calculated
             using :func:`delta_resolution` (i.e., rounded to the
             resolution of `ends_in`).
@@ -235,7 +236,10 @@ def remaining(
         ~datetime.timedelta: Remaining time.
     """
     now = now or datetime.now(datetime_timezone.utc)
-    end_date = start + ends_in
+    if isinstance(ends_in, timedelta):
+        end_date = add_seconds_to_datetime(start, ends_in.total_seconds())
+    else:
+        end_date = start + ends_in
     if relative:
         end_date = delta_resolution(end_date, ends_in).replace(microsecond=0)
 
@@ -333,6 +337,14 @@ def is_naive(dt: datetime) -> bool:
     return dt.tzinfo is None or dt.tzinfo.utcoffset(dt) is None
 
 
+def add_seconds_to_datetime(dt: datetime, seconds: float) -> datetime:
+    """Add elapsed seconds, preserving naive datetime behavior."""
+    delta = timedelta(seconds=seconds)
+    if is_naive(dt):
+        return dt + delta
+    return (dt.astimezone(datetime_timezone.utc) + delta).astimezone(dt.tzinfo)
+
+
 def _can_detect_ambiguous(tz: tzinfo) -> bool:
     """Helper function to determine if a timezone can detect ambiguous times using dateutil."""
 
diff --git a/docs/userguide/calling.rst b/docs/userguide/calling.rst
index 5d236b5c512..03f6e702ed3 100644
--- a/docs/userguide/calling.rst
+++ b/docs/userguide/calling.rst
@@ -267,6 +267,13 @@ a shortcut to set ETA by seconds into the future.
     >>> result.get()    # this takes at least 3 seconds to return
     4
 
+.. note::
+
+    ``countdown`` and numeric ``expires`` values use elapsed seconds across
+    daylight saving time (DST) changes. A value of ``86400`` means 24 hours.
+    When the clock changes by one hour, an interval starting at noon ends
+    at 13:00 the next day across spring-forward, or 11:00 across fall-back.
+
 The task is guaranteed to be executed at some time *after* the
 specified date and time, but not necessarily at that exact time.
 Possible reasons for broken deadlines may include many items waiting
diff --git a/docs/userguide/periodic-tasks.rst b/docs/userguide/periodic-tasks.rst
index 9d7f45dd836..2a943b12c44 100644
--- a/docs/userguide/periodic-tasks.rst
+++ b/docs/userguide/periodic-tasks.rst
@@ -159,7 +159,17 @@ be sent in 30 second intervals (the first task will be sent 30 seconds
 after `celery beat` starts, and then every 30 seconds
 after the last run).
 
-A Crontab like schedule also exists, see the section on `Crontab schedules`_.
+.. note::
+
+    With the default ``relative=False``, numeric and
+    :class:`~datetime.timedelta` schedules use elapsed time across daylight
+    saving time (DST) changes. For example, ``timedelta(days=1)`` is a
+    24-hour interval. When the clock changes by one hour, a task last run
+    at noon becomes due at 13:00 the next day across spring-forward, or
+    11:00 across fall-back.
+
+    To run a task at the same local time every day, use :ref:`beat-crontab`.
+    For example, ``crontab(hour=12, minute=0)`` schedules a task at noon.
 
 Like with :command:`cron`, the tasks may overlap if the first task doesn't complete
 before the next. If that's a concern you should use a locking
```

## 3. Test patch

```diff
diff --git a/t/unit/app/test_amqp.py b/t/unit/app/test_amqp.py
index ee0799d9c08..13789efcd53 100644
--- a/t/unit/app/test_amqp.py
+++ b/t/unit/app/test_amqp.py
@@ -347,6 +347,76 @@ def test_accepts_eta_string(self):
         message = self.app.amqp.as_task_v1(uuid(), 'foo', eta=eta)
         assert message.body['eta'] == eta
 
+    def test_countdown_across_spring_forward(self):
+        self.app.conf.timezone = 'America/New_York'
+        now = datetime(2026, 3, 8, 1, 30, tzinfo=self.app.timezone)
+        assert now.isoformat() == '2026-03-08T01:30:00-05:00'
+
+        message = self.app.amqp.as_task_v1(uuid(), 'foo', now=now, countdown=90 * 60)
+
+        # DST changes the UTC offset from -05:00 to -04:00.
+        assert message.body['eta'] == '2026-03-08T04:00:00-04:00'
+        eta = datetime.fromisoformat(message.body['eta'])
+        assert eta.astimezone(timezone.utc) - now.astimezone(timezone.utc) == timedelta(minutes=90)
+
+    def test_expires_across_spring_forward(self):
+        self.app.conf.timezone = 'America/New_York'
+        now = datetime(2026, 3, 8, 1, 30, tzinfo=self.app.timezone)
+        assert now.isoformat() == '2026-03-08T01:30:00-05:00'
+
+        message = self.app.amqp.as_task_v1(uuid(), 'foo', now=now, expires=90 * 60)
+
+        # DST changes the UTC offset from -05:00 to -04:00.
+        assert message.body['expires'] == '2026-03-08T04:00:00-04:00'
+        expires = datetime.fromisoformat(message.body['expires'])
+        assert expires.astimezone(timezone.utc) - now.astimezone(timezone.utc) == timedelta(minutes=90)
+
+    def test_countdown_across_fall_back(self):
+        self.app.conf.timezone = 'America/New_York'
+        now = datetime(2026, 11, 1, 1, 30, tzinfo=self.app.timezone, fold=0)
+        assert now.isoformat() == '2026-11-01T01:30:00-04:00'
+
+        message = self.app.amqp.as_task_v1(uuid(), 'foo', now=now, countdown=90 * 60)
+
+        # DST changes the UTC offset from -04:00 to -05:00.
+        assert message.body['eta'] == '2026-11-01T02:00:00-05:00'
+        eta = datetime.fromisoformat(message.body['eta'])
+        assert eta.astimezone(timezone.utc) - now.astimezone(timezone.utc) == timedelta(minutes=90)
+
+    def test_expires_across_fall_back(self):
+        self.app.conf.timezone = 'America/New_York'
+        now = datetime(2026, 11, 1, 1, 30, tzinfo=self.app.timezone, fold=0)
+        assert now.isoformat() == '2026-11-01T01:30:00-04:00'
+
+        message = self.app.amqp.as_task_v1(uuid(), 'foo', now=now, expires=90 * 60)
+
+        # DST changes the UTC offset from -04:00 to -05:00.
+        assert message.body['expires'] == '2026-11-01T02:00:00-05:00'
+        expires = datetime.fromisoformat(message.body['expires'])
+        assert expires.astimezone(timezone.utc) - now.astimezone(timezone.utc) == timedelta(minutes=90)
+
+    def test_countdown_from_second_occurrence_of_repeated_hour(self):
+        self.app.conf.timezone = 'America/New_York'
+        now = datetime(2026, 11, 1, 1, 30, tzinfo=self.app.timezone, fold=1)
+        assert now.isoformat() == '2026-11-01T01:30:00-05:00'
+
+        message = self.app.amqp.as_task_v1(uuid(), 'foo', now=now, countdown=15 * 60)
+
+        assert message.body['eta'] == '2026-11-01T01:45:00-05:00'
+        eta = datetime.fromisoformat(message.body['eta'])
+        assert eta.astimezone(timezone.utc) - now.astimezone(timezone.utc) == timedelta(minutes=15)
+
+    def test_expires_from_second_occurrence_of_repeated_hour(self):
+        self.app.conf.timezone = 'America/New_York'
+        now = datetime(2026, 11, 1, 1, 30, tzinfo=self.app.timezone, fold=1)
+        assert now.isoformat() == '2026-11-01T01:30:00-05:00'
+
+        message = self.app.amqp.as_task_v1(uuid(), 'foo', now=now, expires=15 * 60)
+
+        assert message.body['expires'] == '2026-11-01T01:45:00-05:00'
+        expires = datetime.fromisoformat(message.body['expires'])
+        assert expires.astimezone(timezone.utc) - now.astimezone(timezone.utc) == timedelta(minutes=15)
+
 
 class test_AMQP_Base:
     def setup_method(self):
@@ -792,3 +862,73 @@ def t(i):
         assert embed['callbacks'] == [utf8dict(t.s(1)), utf8dict(t.s(2))]
         assert embed['errbacks'] == [utf8dict(t.s(3)), utf8dict(t.s(4))]
         assert embed['chord'] == utf8dict(t.s(5))
+
+    def test_countdown_across_spring_forward(self):
+        self.app.conf.timezone = 'America/New_York'
+        now = datetime(2026, 3, 8, 1, 30, tzinfo=self.app.timezone)
+        assert now.isoformat() == '2026-03-08T01:30:00-05:00'
+
+        message = self.app.amqp.as_task_v2(uuid(), 'foo', now=now, countdown=90 * 60)
+
+        # DST changes the UTC offset from -05:00 to -04:00.
+        assert message.headers['eta'] == '2026-03-08T04:00:00-04:00'
+        eta = datetime.fromisoformat(message.headers['eta'])
+        assert eta.astimezone(timezone.utc) - now.astimezone(timezone.utc) == timedelta(minutes=90)
+
+    def test_expires_across_spring_forward(self):
+        self.app.conf.timezone = 'America/New_York'
+        now = datetime(2026, 3, 8, 1, 30, tzinfo=self.app.timezone)
+        assert now.isoformat() == '2026-03-08T01:30:00-05:00'
+
+        message = self.app.amqp.as_task_v2(uuid(), 'foo', now=now, expires=90 * 60)
+
+        # DST changes the UTC offset from -05:00 to -04:00.
+        assert message.headers['expires'] == '2026-03-08T04:00:00-04:00'
+        expires = datetime.fromisoformat(message.headers['expires'])
+        assert expires.astimezone(timezone.utc) - now.astimezone(timezone.utc) == timedelta(minutes=90)
+
+    def test_countdown_across_fall_back(self):
+        self.app.conf.timezone = 'America/New_York'
+        now = datetime(2026, 11, 1, 1, 30, tzinfo=self.app.timezone, fold=0)
+        assert now.isoformat() == '2026-11-01T01:30:00-04:00'
+
+        message = self.app.amqp.as_task_v2(uuid(), 'foo', now=now, countdown=90 * 60)
+
+        # DST changes the UTC offset from -04:00 to -05:00.
+        assert message.headers['eta'] == '2026-11-01T02:00:00-05:00'
+        eta = datetime.fromisoformat(message.headers['eta'])
+        assert eta.astimezone(timezone.utc) - now.astimezone(timezone.utc) == timedelta(minutes=90)
+
+    def test_expires_across_fall_back(self):
+        self.app.conf.timezone = 'America/New_York'
+        now = datetime(2026, 11, 1, 1, 30, tzinfo=self.app.timezone, fold=0)
+        assert now.isoformat() == '2026-11-01T01:30:00-04:00'
+
+        message = self.app.amqp.as_task_v2(uuid(), 'foo', now=now, expires=90 * 60)
+
+        # DST changes the UTC offset from -04:00 to -05:00.
+        assert message.headers['expires'] == '2026-11-01T02:00:00-05:00'
+        expires = datetime.fromisoformat(message.headers['expires'])
+        assert expires.astimezone(timezone.utc) - now.astimezone(timezone.utc) == timedelta(minutes=90)
+
+    def test_countdown_from_second_occurrence_of_repeated_hour(self):
+        self.app.conf.timezone = 'America/New_York'
+        now = datetime(2026, 11, 1, 1, 30, tzinfo=self.app.timezone, fold=1)
+        assert now.isoformat() == '2026-11-01T01:30:00-05:00'
+
+        message = self.app.amqp.as_task_v2(uuid(), 'foo', now=now, countdown=15 * 60)
+
+        assert message.headers['eta'] == '2026-11-01T01:45:00-05:00'
+        eta = datetime.fromisoformat(message.headers['eta'])
+        assert eta.astimezone(timezone.utc) - now.astimezone(timezone.utc) == timedelta(minutes=15)
+
+    def test_expires_from_second_occurrence_of_repeated_hour(self):
+        self.app.conf.timezone = 'America/New_York'
+        now = datetime(2026, 11, 1, 1, 30, tzinfo=self.app.timezone, fold=1)
+        assert now.isoformat() == '2026-11-01T01:30:00-05:00'
+
+        message = self.app.amqp.as_task_v2(uuid(), 'foo', now=now, expires=15 * 60)
+
+        assert message.headers['expires'] == '2026-11-01T01:45:00-05:00'
+        expires = datetime.fromisoformat(message.headers['expires'])
+        assert expires.astimezone(timezone.utc) - now.astimezone(timezone.utc) == timedelta(minutes=15)
diff --git a/t/unit/app/test_schedules.py b/t/unit/app/test_schedules.py
index 04d178001ba..dae466be2e6 100644
--- a/t/unit/app/test_schedules.py
+++ b/t/unit/app/test_schedules.py
@@ -124,6 +124,134 @@ def test_pickle(self):
         s2 = fun(*args)
         assert s1 == s2
 
+    def test_is_due_across_spring_forward(self):
+        # The task runs every 10 seconds. Now is exactly 10 elapsed seconds after
+        # the last run, so the task should be due now.
+        self.app.conf.timezone = 'Europe/Paris'
+        # The last run is 5 seconds before the clock jumps forward.
+        last_run_at = datetime(2020, 3, 29, 1, 59, 55, tzinfo=self.app.timezone)
+        now = datetime(2020, 3, 29, 3, 0, 5, tzinfo=self.app.timezone)
+        assert last_run_at.isoformat() == '2020-03-29T01:59:55+01:00'
+
+        # DST changes the UTC offset from +01:00 to +02:00.
+        assert now.isoformat() == '2020-03-29T03:00:05+02:00'
+        assert now.astimezone(timezone.utc) - last_run_at.astimezone(timezone.utc) == timedelta(seconds=10)
+
+        s = schedule(10, nowfun=lambda: now, app=self.app)
+        assert s.is_due(last_run_at) == (True, 10)
+
+    def test_is_due_across_spring_forward_relative(self):
+        # The task runs every hour with relative=True. Adding one elapsed hour gives
+        # 03:59:55+02:00, then rounding gives 03:00+02:00, which is exactly now.
+        self.app.conf.timezone = 'Europe/Paris'
+        # The last run is 5 seconds before the clock jumps forward.
+        last_run_at = datetime(2020, 3, 29, 1, 59, 55, tzinfo=self.app.timezone)
+        now = datetime(2020, 3, 29, 3, 0, tzinfo=self.app.timezone)
+        assert last_run_at.isoformat() == '2020-03-29T01:59:55+01:00'
+
+        # DST changes the UTC offset from +01:00 to +02:00.
+        assert now.isoformat() == '2020-03-29T03:00:00+02:00'
+        assert now.astimezone(timezone.utc) - last_run_at.astimezone(timezone.utc) == timedelta(seconds=5)
+
+        s = schedule(timedelta(hours=1), relative=True, nowfun=lambda: now, app=self.app)
+        assert s.is_due(last_run_at) == (True, 3600)
+
+    def test_is_not_due_before_spring_forward(self):
+        # The task runs every 10 seconds. Now is only 3 elapsed seconds after
+        # the last run, so the task should not be due yet, with 7 seconds remaining.
+        self.app.conf.timezone = 'Europe/Paris'
+        # The last run is 5 seconds before the clock jumps forward.
+        last_run_at = datetime(2020, 3, 29, 1, 59, 55, tzinfo=self.app.timezone)
+        now = datetime(2020, 3, 29, 1, 59, 58, tzinfo=self.app.timezone)
+        assert last_run_at.isoformat() == '2020-03-29T01:59:55+01:00'
+
+        # Both times are before the clock jumps from 02:00 to 03:00.
+        assert now.isoformat() == '2020-03-29T01:59:58+01:00'
+        assert now.astimezone(timezone.utc) - last_run_at.astimezone(timezone.utc) == timedelta(seconds=3)
+
+        s = schedule(10, nowfun=lambda: now, app=self.app)
+        assert s.is_due(last_run_at) == (False, 7)
+
+    def test_is_not_due_before_spring_forward_relative(self):
+        # The task runs every hour with relative=True. Adding one elapsed hour gives
+        # 03:59:55+02:00, then rounding gives 03:00+02:00, only 2 seconds after now.
+        self.app.conf.timezone = 'Europe/Paris'
+        # The last run is 5 seconds before the clock jumps forward.
+        last_run_at = datetime(2020, 3, 29, 1, 59, 55, tzinfo=self.app.timezone)
+        now = datetime(2020, 3, 29, 1, 59, 58, tzinfo=self.app.timezone)
+        assert last_run_at.isoformat() == '2020-03-29T01:59:55+01:00'
+
+        # Both times are before the clock jumps from 02:00 to 03:00.
+        assert now.isoformat() == '2020-03-29T01:59:58+01:00'
+        assert now.astimezone(timezone.utc) - last_run_at.astimezone(timezone.utc) == timedelta(seconds=3)
+
+        s = schedule(timedelta(hours=1), relative=True, nowfun=lambda: now, app=self.app)
+        assert s.is_due(last_run_at) == (False, 2)
+
+    def test_is_due_across_fall_back(self):
+        # The task runs every 10 seconds. Now is exactly 10 elapsed seconds after
+        # the last run, so the task should be due now.
+        self.app.conf.timezone = 'Europe/Paris'
+        # The last run is 5 seconds before the clock goes back.
+        last_run_at = datetime(2020, 10, 25, 2, 59, 55, tzinfo=self.app.timezone, fold=0)
+        now = datetime(2020, 10, 25, 2, 0, 5, tzinfo=self.app.timezone, fold=1)
+        assert last_run_at.isoformat() == '2020-10-25T02:59:55+02:00'
+
+        # DST changes the UTC offset from +02:00 to +01:00.
+        assert now.isoformat() == '2020-10-25T02:00:05+01:00'
+        assert now.astimezone(timezone.utc) - last_run_at.astimezone(timezone.utc) == timedelta(seconds=10)
+
+        s = schedule(10, nowfun=lambda: now, app=self.app)
+        assert s.is_due(last_run_at) == (True, 10)
+
+    def test_is_due_across_fall_back_relative(self):
+        # The task runs every hour with relative=True. Adding one elapsed hour gives
+        # 02:59:55+01:00 (fold=1), then rounding gives 02:00+01:00, which is exactly now.
+        self.app.conf.timezone = 'Europe/Paris'
+        # The last run is 5 seconds before the clock goes back.
+        last_run_at = datetime(2020, 10, 25, 2, 59, 55, tzinfo=self.app.timezone, fold=0)
+        now = datetime(2020, 10, 25, 2, 0, tzinfo=self.app.timezone, fold=1)
+        assert last_run_at.isoformat() == '2020-10-25T02:59:55+02:00'
+
+        # DST changes the UTC offset from +02:00 to +01:00.
+        assert now.isoformat() == '2020-10-25T02:00:00+01:00'
+        assert now.astimezone(timezone.utc) - last_run_at.astimezone(timezone.utc) == timedelta(seconds=5)
+
+        s = schedule(timedelta(hours=1), relative=True, nowfun=lambda: now, app=self.app)
+        assert s.is_due(last_run_at) == (True, 3600)
+
+    def test_is_not_due_before_fall_back(self):
+        # The task runs every 10 seconds. Now is only 3 elapsed seconds after
+        # the last run, so the task should not be due yet, with 7 seconds remaining.
+        self.app.conf.timezone = 'Europe/Paris'
+        # The last run is 5 seconds before the clock goes back.
+        last_run_at = datetime(2020, 10, 25, 2, 59, 55, tzinfo=self.app.timezone, fold=0)
+        now = datetime(2020, 10, 25, 2, 59, 58, tzinfo=self.app.timezone, fold=0)
+        assert last_run_at.isoformat() == '2020-10-25T02:59:55+02:00'
+
+        # Both times are in the first occurrence, before the clock goes back.
+        assert now.isoformat() == '2020-10-25T02:59:58+02:00'
+        assert now.astimezone(timezone.utc) - last_run_at.astimezone(timezone.utc) == timedelta(seconds=3)
+
+        s = schedule(10, nowfun=lambda: now, app=self.app)
+        assert s.is_due(last_run_at) == (False, 7)
+
+    def test_is_not_due_before_fall_back_relative(self):
+        # The task runs every hour with relative=True. Adding one elapsed hour gives
+        # 02:59:55+01:00 (fold=1), then rounding gives 02:00+01:00, 2 seconds after now.
+        self.app.conf.timezone = 'Europe/Paris'
+        # The last run is 5 seconds before the clock goes back.
+        last_run_at = datetime(2020, 10, 25, 2, 59, 55, tzinfo=self.app.timezone, fold=0)
+        now = datetime(2020, 10, 25, 2, 59, 58, tzinfo=self.app.timezone, fold=0)
+        assert last_run_at.isoformat() == '2020-10-25T02:59:55+02:00'
+
+        # Both times are in the first occurrence, before the clock goes back.
+        assert now.isoformat() == '2020-10-25T02:59:58+02:00'
+        assert now.astimezone(timezone.utc) - last_run_at.astimezone(timezone.utc) == timedelta(seconds=3)
+
+        s = schedule(timedelta(hours=1), relative=True, nowfun=lambda: now, app=self.app)
+        assert s.is_due(last_run_at) == (False, 2)
+
 
 # Module-level helper used as crontab(nowfun=...) in pickling tests.
 # Defined at top level so it is picklable/serializable.
diff --git a/t/unit/utils/test_time.py b/t/unit/utils/test_time.py
index ba47f9074e5..f83e5b2c745 100644
--- a/t/unit/utils/test_time.py
+++ b/t/unit/utils/test_time.py
@@ -5,6 +5,7 @@
 from unittest.mock import Mock, patch
 
 import pytest
+from dateutil import tz as dateutil_tz
 
 if sys.version_info >= (3, 9):
     from zoneinfo import ZoneInfo
@@ -12,7 +13,7 @@
     from backports.zoneinfo import ZoneInfo
 
 from celery.utils.iso8601 import parse_iso8601
-from celery.utils.time import (LocalTimezone, _is_imaginary, delta_resolution, ffwd,
+from celery.utils.time import (LocalTimezone, _is_imaginary, add_seconds_to_datetime, delta_resolution, ffwd,
                                get_exponential_backoff_interval, humanize_seconds, localize, make_aware,
                                maybe_iso8601, maybe_make_aware, maybe_timedelta, rate, remaining, timezone,
                                utcoffset)
@@ -230,6 +231,19 @@ def test_remaining():
     assert next_run_edt == next_actual_time
 
 
+def test_remaining_across_fall_back():
+    paris_tz = ZoneInfo('Europe/Paris')
+    start = datetime(2020, 10, 25, 2, 59, 55, tzinfo=paris_tz, fold=0)
+    now = datetime(2020, 10, 25, 2, 0, 5, tzinfo=paris_tz, fold=1)
+    assert start.isoformat() == '2020-10-25T02:59:55+02:00'
+
+    # DST changes the UTC offset from +02:00 to +01:00.
+    assert now.isoformat() == '2020-10-25T02:00:05+01:00'
+    assert now.astimezone(_timezone.utc) - start.astimezone(_timezone.utc) == timedelta(seconds=10)
+
+    assert remaining(start, timedelta(seconds=10), now) == timedelta(0)
+
+
 class test_timezone:
 
     def test_get_timezone_with_zoneinfo(self):
@@ -468,3 +482,83 @@ def test_valid_random_range(self, rr):
         get_exponential_backoff_interval(
             factor=40, retries=10, maximum=maximum, full_jitter=True)
         rr.assert_called_once_with(maximum + 1)
+
+
+class test_add_seconds_to_datetime:
+
+    def test_across_spring_forward(self):
+        now = datetime(2026, 3, 8, 1, 30, tzinfo=ZoneInfo('America/New_York'))
+        assert now.isoformat() == '2026-03-08T01:30:00-05:00'
+
+        result = add_seconds_to_datetime(now, 90 * 60)
+
+        # DST changes the UTC offset from -05:00 to -04:00.
+        assert result.isoformat() == '2026-03-08T04:00:00-04:00'
+        assert result.astimezone(_timezone.utc) - now.astimezone(_timezone.utc) == timedelta(minutes=90)
+
+    def test_naive_datetime(self):
+        now = datetime(2026, 3, 8, 1, 30)
+
+        result = add_seconds_to_datetime(now, 90 * 60)
+
+        assert result == datetime(2026, 3, 8, 3, 0)
+
+    def test_across_fall_back(self):
+        now = datetime(2026, 11, 1, 1, 30, tzinfo=ZoneInfo('America/New_York'), fold=0)
+        assert now.isoformat() == '2026-11-01T01:30:00-04:00'
+
+        result = add_seconds_to_datetime(now, 90 * 60)
+
+        # DST changes the UTC offset from -04:00 to -05:00.
+        assert result.isoformat() == '2026-11-01T02:00:00-05:00'
+        assert result.astimezone(_timezone.utc) - now.astimezone(_timezone.utc) == timedelta(minutes=90)
+
+    def test_second_occurrence_of_repeated_hour(self):
+        now = datetime(2026, 11, 1, 1, 30, tzinfo=ZoneInfo('America/New_York'), fold=1)
+        assert now.isoformat() == '2026-11-01T01:30:00-05:00'
+
+        result = add_seconds_to_datetime(now, 15 * 60)
+
+        assert result.isoformat() == '2026-11-01T01:45:00-05:00'
+        assert result.fold == 1
+        assert result.astimezone(_timezone.utc) - now.astimezone(_timezone.utc) == timedelta(minutes=15)
+
+    def test_local_timezone(self):
+        local_timezone = LocalTimezone()
+        now = datetime(2026, 6, 15, 1, 30, tzinfo=local_timezone)
+
+        result = add_seconds_to_datetime(now, 90 * 60)
+
+        # Adding 90 minutes must keep the correct local offset and elapsed duration.
+        assert result.utcoffset() == local_timezone.utcoffset(result)
+        assert result.astimezone(_timezone.utc) - now.astimezone(_timezone.utc) == timedelta(minutes=90)
+
+    def test_dateutil_timezone_across_spring_forward(self):
+        now = datetime(2026, 3, 8, 1, 30, tzinfo=dateutil_tz.gettz('America/New_York'))
+        assert now.isoformat() == '2026-03-08T01:30:00-05:00'
+
+        result = add_seconds_to_datetime(now, 90 * 60)
+
+        # DST skips an hour, so 90 elapsed minutes from 01:30 end at 04:00.
+        assert result.isoformat() == '2026-03-08T04:00:00-04:00'
+        assert result.astimezone(_timezone.utc) - now.astimezone(_timezone.utc) == timedelta(minutes=90)
+
... (19 more lines, see the PR)
```

## 4. FAIL_TO_PASS tests (first 40)

- `t/unit/app/test_amqp.py::test_AMQP_proto1::test_countdown_across_fall_back`
- `t/unit/app/test_amqp.py::test_AMQP_proto1::test_countdown_across_spring_forward`
- `t/unit/app/test_amqp.py::test_AMQP_proto1::test_countdown_from_second_occurrence_of_repeated_hour`
- `t/unit/app/test_amqp.py::test_AMQP_proto1::test_expires_across_fall_back`
- `t/unit/app/test_amqp.py::test_AMQP_proto1::test_expires_across_spring_forward`
- `t/unit/app/test_amqp.py::test_AMQP_proto1::test_expires_from_second_occurrence_of_repeated_hour`
- `t/unit/app/test_amqp.py::test_as_task_v2::test_countdown_across_fall_back`
- `t/unit/app/test_amqp.py::test_as_task_v2::test_countdown_across_spring_forward`
- `t/unit/app/test_amqp.py::test_as_task_v2::test_countdown_from_second_occurrence_of_repeated_hour`
- `t/unit/app/test_amqp.py::test_as_task_v2::test_expires_across_fall_back`
- `t/unit/app/test_amqp.py::test_as_task_v2::test_expires_across_spring_forward`
- `t/unit/app/test_amqp.py::test_as_task_v2::test_expires_from_second_occurrence_of_repeated_hour`
- `t/unit/app/test_schedules.py::test_schedule::test_is_due_across_fall_back`
- `t/unit/app/test_schedules.py::test_schedule::test_is_due_across_fall_back_relative`
- `t/unit/app/test_schedules.py::test_schedule::test_is_not_due_before_fall_back`
- `t/unit/app/test_schedules.py::test_schedule::test_is_not_due_before_fall_back_relative`
- `t/unit/utils/test_time.py::test_LocalTimezone::test_daylight`
- `t/unit/utils/test_time.py::test_LocalTimezone::test_fromutc_with_negative_offset`
- `t/unit/utils/test_time.py::test_add_seconds_to_datetime::test_across_fall_back`
- `t/unit/utils/test_time.py::test_add_seconds_to_datetime::test_across_spring_forward`
- `t/unit/utils/test_time.py::test_add_seconds_to_datetime::test_dateutil_timezone_across_spring_forward`
- `t/unit/utils/test_time.py::test_add_seconds_to_datetime::test_fixed_offset_timezone`
- `t/unit/utils/test_time.py::test_add_seconds_to_datetime::test_local_timezone`
- `t/unit/utils/test_time.py::test_add_seconds_to_datetime::test_naive_datetime`
- `t/unit/utils/test_time.py::test_add_seconds_to_datetime::test_second_occurrence_of_repeated_hour`
- `t/unit/utils/test_time.py::test_add_seconds_to_datetime::test_utc_timezone`
- `t/unit/utils/test_time.py::test_delta_resolution[delta0-expected0]`
- `t/unit/utils/test_time.py::test_delta_resolution[delta1-expected1]`
- `t/unit/utils/test_time.py::test_delta_resolution[delta2-expected2]`
- `t/unit/utils/test_time.py::test_delta_resolution[delta3-None]`
- `t/unit/utils/test_time.py::test_ffwd::test_radd_with_unknown_gives_NotImplemented`
- `t/unit/utils/test_time.py::test_ffwd::test_repr`
- `t/unit/utils/test_time.py::test_get_exponential_backoff_interval::test_bound_by_maximum`
- `t/unit/utils/test_time.py::test_get_exponential_backoff_interval::test_negative_values`
- `t/unit/utils/test_time.py::test_get_exponential_backoff_interval::test_valid_random_range`
- `t/unit/utils/test_time.py::test_get_exponential_backoff_interval::test_with_jitter`
- `t/unit/utils/test_time.py::test_get_exponential_backoff_interval::test_without_jitter`
- `t/unit/utils/test_time.py::test_humanize_seconds[0-now]`
- `t/unit/utils/test_time.py::test_humanize_seconds[1-1.00`
- `t/unit/utils/test_time.py::test_humanize_seconds[14400-4.00`
