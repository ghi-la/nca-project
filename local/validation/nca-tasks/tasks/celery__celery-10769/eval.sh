#!/bin/bash
set -uxo pipefail
cd /testbed
git config --global --add safe.directory /testbed
git status
git -c core.fileMode=false diff 5465f66c9101ac2994f332a2ccaa440c27221d8c
git checkout 5465f66c9101ac2994f332a2ccaa440c27221d8c -- t/unit/app/test_amqp.py t/unit/app/test_schedules.py t/unit/utils/test_time.py
git apply -v - <<'EOF_NCA_TEST_PATCH_7f3a'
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
+    def test_fixed_offset_timezone(self):
+        now = datetime(2026, 3, 8, 1, 30, tzinfo=_timezone(timedelta(hours=-5)))
+        assert now.isoformat() == '2026-03-08T01:30:00-05:00'
+
+        result = add_seconds_to_datetime(now, 90 * 60)
+
+        # A fixed UTC-05:00 offset stays the same even on a DST transition date.
+        assert result.isoformat() == '2026-03-08T03:00:00-05:00'
+        assert result.astimezone(_timezone.utc) - now.astimezone(_timezone.utc) == timedelta(minutes=90)
+
+    def test_utc_timezone(self):
+        now = datetime(2026, 3, 8, 6, 30, tzinfo=_timezone.utc)
+        assert now.isoformat() == '2026-03-08T06:30:00+00:00'
+
+        result = add_seconds_to_datetime(now, 90 * 60)
+
+        # UTC input stays in UTC after adding 90 minutes.
+        assert result.isoformat() == '2026-03-08T08:00:00+00:00'
+        assert result.astimezone(_timezone.utc) - now.astimezone(_timezone.utc) == timedelta(minutes=90)
EOF_NCA_TEST_PATCH_7f3a
: '>>>>> Start Test Output'
pytest -rA --color=no -p no:cacheprovider --continue-on-collection-errors t/unit/app/test_amqp.py t/unit/app/test_schedules.py t/unit/utils/test_time.py
: '>>>>> End Test Output'
git checkout 5465f66c9101ac2994f332a2ccaa440c27221d8c -- t/unit/app/test_amqp.py t/unit/app/test_schedules.py t/unit/utils/test_time.py
